#!/usr/bin/env python3
"""Deploy build/ to an Algorand node in a container, and check what the contract
makes of the answers of another contract, valid and not.

Needs Docker, and `make compile` first. The node is a private network that this
starts, publishes no ports, and is removed at the end.

Values are encoded here as js/stdlib/ts/ALGO_compiled.ts does it.
"""

import base64
import hashlib
import itertools
import json
import os
import re
import subprocess
import sys
import time

IMAGE = os.environ.get(
    "ALGOD_IMAGE",
    "algorand/algod@sha256:6b42341b5b426cf68083a7292fd17e95dd4d14026918d6b8703c4f980018d0d5",
)
BUILD = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "build")

# The contract that is called. It returns the first bytes of its first argument,
# as many as its second says, or nothing at all if that is over 48.
ORACLE = """#pragma version 8
txn ApplicationID
bz done
txna ApplicationArgs 2
btoi
int 48
>
bnz done
byte 0x151f7c75
txna ApplicationArgs 1
int 0
txna ApplicationArgs 2
btoi
substring3
concat
log
done:
int 1
"""


def docker(*args, **kw):
    return subprocess.run(["docker", *args], capture_output=True, text=True, **kw)


def u(n):
    return n.to_bytes(8, "big")


class Node:
    def __init__(self):
        r = docker("run", "-d", "-e", "DEV_MODE=1", "-e", "START_KMD=1", IMAGE)
        if r.returncode:
            sys.exit("cannot start the node: " + r.stderr)
        self.id = r.stdout.strip()
        self.notes = itertools.count()

    def sh(self, script, **kw):
        return docker("exec", "-i", "-u", "algorand", "-w", "/tmp", self.id, "bash", "-c", script, **kw)

    def deploy(self):
        # The selector of each method, from the `match` that chooses it
        with open(os.path.join(BUILD, "index.main.appApproval.teal")) as h:
            m = re.search(r"pushbytess (.*)\n(?:.*\n){1,2}?match (.*)", h.read())
        self.sel = {
            re.match(r"Ops_[a-z]+|_reachp_\d+", name)[0]: base64.b64decode(sel)
            for sel, name in zip(re.findall(r"base64\((.*?)\)", m[1]), m[2].split("//")[0].split())
        }
        # Using `goal` while the network is being made can stop it
        for _ in range(120):
            r = docker("logs", self.id)
            if "Successfully started an Algorand node" in r.stdout + r.stderr:
                break
            time.sleep(0.5)
        r = self.sh("goal account list")
        accts = re.findall(r"\b[A-Z2-7]{58}\b", r.stdout)
        if not accts:
            sys.exit("the node did not start: " + r.stdout + r.stderr)
        self.acct = accts[0]
        for f in ("Approval", "Clear"):
            with open(os.path.join(BUILD, "index.main.app%s.teal" % f)) as h:
                self.sh("cat > %s.teal" % f, input=h.read())
        self.sh("cat > Oracle.teal", input=ORACLE)
        self.oracle = self.create("Oracle", 0, 0)
        self.app = self.create("Approval", 1, 1)
        r = self.sh("goal app info --app-id " + self.app)
        self.addr = re.search(r"Application account:\s+(\w+)", r.stdout)[1]
        self.call("_reachp_0", u(0), pay=100000)

    def create(self, prog, byteslices, pages):
        r = self.sh(
            "goal app create --creator %s --approval-prog %s.teal --clear-prog Clear.teal --global-byteslices %d"
            " --global-ints 0 --local-byteslices 0 --local-ints 0 --extra-pages %d" % (self.acct, prog, byteslices, pages)
        )
        m = re.search(r"app index (\d+)", r.stdout)
        if not m:
            sys.exit("not deployed: " + r.stdout + r.stderr)
        return m[1]

    # What the contract returns, or None if it refuses
    def call(self, name, *args, pay=0):
        b64 = lambda b: "b64:" + base64.b64encode(b).decode()
        app = "goal app call --app-id %s -f %s --note %d --fee 2000 --foreign-app %s %s -o a.tx" % (
            self.app,
            self.acct,
            next(self.notes),
            self.oracle,
            " ".join("--app-arg " + b64(a) for a in (self.sel[name], *args)),
        )
        send = "goal clerk send -f %s -t %s -a %d -o p.tx" % (self.acct, self.addr, pay)
        r = self.sh(
            "set -e; rm -f *.tx; %s; %s; cat p.tx a.tx > g.tx; goal clerk group -i g.tx -o gg.tx;"
            "goal clerk sign -i gg.tx -o s.tx; goal clerk rawsend -f s.tx" % (send, app)
        )
        txids = re.findall(r"Transaction (\w+) committed", r.stdout)
        if len(txids) != 2:
            self.why = r.stdout + r.stderr
            return None
        # `goal` names the two in either order
        r = self.sh(
            "for t in %s; do "
            'curl -s -H "X-Algo-API-Token: $(cat $ALGORAND_DATA/algod.token)"'
            " http://localhost:8080/v2/transactions/pending/$t | tr -d '\\n'; echo; done" % " ".join(txids)
        )
        for line in r.stdout.splitlines():
            for log in map(base64.b64decode, json.loads(line).get("logs", [])):
                if log[:4] == bytes.fromhex("151f7c75"):
                    return log[4:]
        if name.startswith("_reachp"):
            return b""
        self.why = "it returned nothing"
        return None


def main():
    node = Node()
    failed = count = 0

    # `want` is what the contract returns if the other one answers with the first
    # `length` of these bytes, or None if it must fail
    def check(what, want, name, answer, length=None):
        nonlocal failed, count
        count += 1
        length = len(answer) if length is None else length
        got = node.call("Ops_" + name, u(int(node.oracle)), answer + bytes(48 - len(answer)), u(length))
        if got != want:
            failed += 1
            show = lambda x: "refused" if x is None else x.hex()
            print("FAIL %s: %s, not %s%s" % (what, show(got), show(want), ": " + node.why.strip()[-300:] if got is None else ""))

    # The answers are encoded like the values
    pair = lambda b: u(7) + bytes([b])
    # Item is a byte for the variant, and 10 for the largest: a UInt, and a
    # Maybe(Bool) of two bytes
    some = lambda b: bytes([2]) + u(5) + bytes([1, b])
    recs = lambda b, tag=1: bytes([1, b]) + u(1) + b"\0\0" + u(2) + bytes([tag, b]) + u(9)
    rec = lambda a, d: bytes([a]) + u(3) + bytes([d])
    try:
        node.deploy()
        for b in (0, 1, 2, 128, 255):
            v = min(b, 1)
            n = 2 - v
            w = ", Bool %d" % b
            check("bool" + w, u(n) + u(n) + bytes([v]), "bool", bytes([b]))
            check("pair" + w, u(n) + u(n) + pair(v) + hashlib.sha256(pair(v)).digest(), "pair", pair(b))
            check("bools" + w, bytes([v, 0, 1, 0, v]), "bools", bytes([b, 0, 1, 0, b]))
            check("item F" + w, u(n) + bytes([1, v]) + bytes(9), "item", bytes([1, b]) + bytes(9))
            check("item G" + w, u(5 + n) + some(v), "item", some(b))
            check("rec, first" + w, rec(v, 0), "rec", rec(b, 0))
            check("rec, last" + w, rec(1, v), "rec", rec(1, b))
            check("recs" + w, recs(v), "recs", recs(b))
        check("item E", u(0) + bytes(11), "item", bytes(11))
        # Where another variant has a Bool, a Data can have anything
        junk = b"\0" + b"\xa5" * 10
        check("item E, junk", u(0) + junk, "item", junk)
        junk = b"\2" + u(5) + b"\0\xa5"
        check("item G None, junk", u(5) + junk, "item", junk)
        for tag in (3, 128, 255):
            check("item, variant %d" % tag, None, "item", bytes([tag]) + bytes(10))
        check("recs, no such variant", None, "recs", recs(0, tag=2))
        text = b"Hello, world"
        check("bytes", text, "bytes", text)
        for what, name, answer in (
            ("bool", "bool", b"\1"),
            ("pair", "pair", pair(1)),
            ("bools", "bools", b"\1" * 5),
            ("bytes", "bytes", text),
            ("item E", "item", bytes(11)),
            ("rec", "rec", rec(1, 1)),
            ("recs", "recs", recs(1)),
        ):
            check(what + " too short", None, name, answer, len(answer) - 1)
            check(what + " empty", None, name, answer, 0)
            check(what + " missing", None, name, answer, 49)
        # Bytes to spare are ignored
        check("bool to spare", u(1) + u(1) + b"\1", "bool", b"\1\0")
        check("pair to spare", u(1) + u(1) + pair(1) + hashlib.sha256(pair(1)).digest(), "pair", pair(1) + b"\xff" * 5)
        check("bytes to spare", text, "bytes", text + b"!!")
        check("item to spare", u(0) + bytes(11), "item", bytes(11) + b"\xff")
        check("none", u(1), "none", b"")
        check("none to spare", u(1), "none", b"abc")
        check("none missing", None, "none", b"", 49)
    finally:
        docker("rm", "-f", node.id)
    print("%d checks, %d failed" % (count, failed))
    sys.exit(1 if failed else 0)


main()
