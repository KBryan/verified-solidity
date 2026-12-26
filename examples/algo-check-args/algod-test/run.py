#!/usr/bin/env python3
"""Deploy build/ to an Algorand node in a container, and check that the
contract takes each valid argument, and refuses each that is not.

Needs Docker, and `make compile` first. The node is a private network that this
starts, publishes no ports, and is removed at the end.

Values are encoded here as js/stdlib/ts/ALGO_compiled.ts does it.
"""

import base64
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
            re.match(r"Ops_[a-z]+|V_see|_reachp_\d+", name)[0]: base64.b64decode(sel)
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
        r = self.sh(
            "goal app create --creator %s --approval-prog Approval.teal --clear-prog Clear.teal"
            " --global-byteslices 1 --global-ints 0 --local-byteslices 0 --local-ints 0 --extra-pages 1" % self.acct
        )
        m = re.search(r"app index (\d+)", r.stdout)
        if not m:
            sys.exit("not deployed: " + r.stdout + r.stderr)
        self.app = m[1]
        r = self.sh("goal app info --app-id " + self.app)
        self.addr = re.search(r"Application account:\s+(\w+)", r.stdout)[1]
        self.call("_reachp_0", u(0), pay=100000)

    # What the contract returns, or None if it refuses
    def call(self, name, *args, pay=0):
        b64 = lambda b: "b64:" + base64.b64encode(b).decode()
        app = "goal app call --app-id %s -f %s --note %d --fee 1000 %s -o a.tx" % (
            self.app,
            self.acct,
            next(self.notes),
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

    # `want` is what the contract returns, or None if it must refuse
    def check(what, want, name, *args):
        nonlocal failed, count
        count += 1
        got = node.call(name, *args)
        if got != (want if want is None or isinstance(want, bytes) else u(want)):
            failed += 1
            print("FAIL %s: %s" % (what, "refused: " + node.why if got is None else "accepted, returns " + got.hex()))

    pair = lambda b: u(7) + bytes([b])
    zeros = lambda n, *at: bytes(dict(at).get(i, 0) for i in range(n))
    # Item is a byte for the variant, and 10 for the largest: a UInt, and a
    # Maybe(Bool) of two bytes
    some = lambda b: bytes([2]) + u(5) + bytes([1, b])
    recs = lambda b, tag=1: (b"\0\0" + u(1)) * 2 + bytes([tag, b]) + u(9)
    try:
        node.deploy()
        for b, want in ((0, 2), (1, 1), (2, None), (128, None)):
            check("pair, Bool %d" % b, want, "Ops_pair", pair(b))
            check("top, Bool %d" % b, want, "Ops_top", bytes([b]))
            check("view, Bool %d" % b, want, "V_see", pair(b))
            check("item F, Bool %d" % b, want, "Ops_item", bytes([1, b]) + bytes(9))
            check("item G, Bool %d" % b, want and 5 + want, "Ops_item", some(b))
            check("recs, Bool %d" % b, want and 9, "Ops_recs", recs(b))
            check("many, Bool %d" % b, want and {1: 15, 2: 1}[want], "Ops_many", *map(u, range(1, 15)), u(15) + bytes([b]))
            check("bools, last is %d" % b, want, "Ops_bools", zeros(40, (39, b)))
            check("bools, first is %d" % b, want and 2, "Ops_bools", zeros(40, (0, b)))
        check("item E", 0, "Ops_item", bytes(11))
        # Padding is not checked, also where another variant has a Bool
        check("item E, junk", 0, "Ops_item", b"\0" + b"\xa5" * 10)
        check("item F, junk", 1, "Ops_item", b"\1\1" + b"\xa5" * 9)
        check("item G None, junk", 5, "Ops_item", b"\2" + u(5) + b"\0\xa5")
        check("item, no such variant", None, "Ops_item", b"\3" + bytes(10))
        check("recs, no such variant", None, "Ops_recs", recs(0, tag=2))
        check("two", 3, "Ops_two", u(1) + u(2), u(3))
        for what, args in (
            ("tuple too long", (u(1) + u(2) + b"\xff", u(3))),
            ("tuple too long by a UInt", (u(1) + u(2) + u(9), u(3))),
            ("tuple too short", (u(1), u(3))),
            ("UInt too short", (u(1) + u(2), b"\3")),
            ("UInt too long", (u(1) + u(2), b"\0" + u(3))),
            ("UInt empty", (u(1) + u(2), b"")),
        ):
            check(what, None, "Ops_two", *args)
        check("Bool too long", None, "Ops_top", b"\0\1")
        check("Bool empty", None, "Ops_top", b"")
        # The same through the method for all publications of the step: the
        # time, then a byte for the API and its arguments. The largest are the
        # 121 bytes of `many`, and `pair` is the fourth.
        msg = lambda api, args: u(0) + bytes([api]) + args + bytes(121 - len(args))
        check("publish pair", b"", "_reachp_2", msg(3, pair(1)))
        check("publish pair, Bool 2", None, "_reachp_2", msg(3, pair(2)))
        check("publish item, Bool 2", None, "_reachp_2", msg(1, some(2)))
        check("publish, no such API", None, "_reachp_2", msg(7, b""))
        check("publish, too long", None, "_reachp_2", msg(3, pair(1)) + b"\0")
    finally:
        docker("rm", "-f", node.id)
    print("%d checks, %d failed" % (count, failed))
    sys.exit(1 if failed else 0)


main()
