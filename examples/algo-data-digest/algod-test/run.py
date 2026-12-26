#!/usr/bin/env python3
"""Deploy build/ to an Algorand node in a container, and check that equal
values have equal digests, whatever the caller puts in the padding.

Needs Docker, and `make compile` first. The node is a private network that this
starts, publishes no ports, and is removed at the end.

Values are encoded here as js/stdlib/ts/ALGO_compiled.ts does it: a `Data` is a
byte for the variant, then its value, then padding up to the largest variant.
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


def docker(*args, **kw):
    return subprocess.run(["docker", *args], capture_output=True, text=True, **kw)


def u(n):
    return n.to_bytes(8, "big")


def data(size, tag, payload=b"", junk=False):
    pad = size - len(payload)
    return bytes([tag]) + payload + (b"\xa5" * pad if junk else bytes(pad))


# type Maybe(UInt), and Item and Deep of index.rsh. Variants are in the order of
# their names. `j` says whether there is junk in the padding, at every depth.
def maybe(j, n=None):
    return data(8, 0, b"", j) if n is None else data(8, 1, u(n), j)


ITEM = {
    "Empty": lambda j: data(40, 0, b"", j),
    "Potion 7": lambda j: data(40, 1, u(7), j),
    "Potion 0": lambda j: data(40, 1, u(0), j),
    "Sword": lambda j: data(40, 2, u(9) + b"\x11" * 32, j),
}
DEEP = {
    "A None": lambda j: data(82, 0, maybe(j), j),
    "A Some": lambda j: data(82, 0, maybe(j, 5), j),
    "B": lambda j: data(82, 1, ITEM["Potion 7"](j) + ITEM["Empty"](j), j),
    "C": lambda j: data(82, 2, b"\x01" + maybe(j), j),
    "D": lambda j: data(82, 3, b"", j),
}


def rec(j):
    return u(5) + ITEM["Potion 7"](j) + maybe(j) + b"abc"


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
            re.sub(r"__.*", "", name): base64.b64decode(sel)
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
        # If a method needs more budget, then it calls a companion contract, so
        # many times. The contract makes it when it is first called.
        with open(os.path.join(BUILD, "index.main.mjs")) as h:
            info = re.search(r"companionInfo: (null|\{[^}]*\})", h.read())[1]
        self.companion = None
        self.extra = {"Ops_" + k: int(v) for k, v in re.findall(r"_api_Ops_([a-z]+)\d+: (\d+)", info)}
        if info == "null":
            self.call("_reachp_0", u(0), pay=100000)
        else:
            self.extra["_reachp_0"] = 1
            self.call("_reachp_0", u(0), pay=200000)
            self.companion = next(i["application-index"] for t in self.txs for i in t.get("inner-txns", []))

    # What the contract returns, or None if it refuses
    def call(self, name, *args, pay=0, box=None):
        b64 = lambda b: "b64:" + base64.b64encode(b).decode()
        app = "goal app call --app-id %s -f %s --note %d --fee %d %s %s %s -o a.tx" % (
            self.app,
            self.acct,
            next(self.notes),
            1000 * (1 + self.extra.get(name, 0)),
            " ".join("--app-arg " + b64(a) for a in (self.sel[name], *args)),
            "--box " + b64(box) if box else "",
            "--foreign-app %d" % self.companion if self.companion else "",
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
        self.txs = [json.loads(line) for line in r.stdout.splitlines()]
        for tx in self.txs:
            for log in map(base64.b64decode, tx.get("logs", [])):
                if log[:4] == bytes.fromhex("151f7c75"):
                    return log[4:]
        if name.startswith("_reachp"):
            return b""
        self.why = "it returned nothing"
        return None


def main():
    node = Node()
    failed = count = 0

    def check(what, got, want):
        nonlocal failed, count
        count += 1
        if got != want:
            failed += 1
            print("FAIL %s: %s, not %s" % (what, got.hex() if got is not None else "refused: " + node.why, want.hex()))

    try:
        node.deploy()
        sha = lambda *bs: hashlib.sha256(b"".join(bs)).digest()
        for j in (False, True):
            w = " with junk" if j else ""
            for n, v in ITEM.items():
                check("digest(%s)%s" % (n, w), node.call("Ops_item", v(j)), sha(v(False)))
            for n, v in DEEP.items():
                check("digest(%s)%s" % (n, w), node.call("Ops_deep", v(j)), sha(v(False)))
            check("digest(rec, 4)" + w, node.call("Ops_rec", rec(j), u(4)), sha(rec(False), u(4)))
            arr = lambda j: ITEM["Sword"](j) + ITEM["Empty"](j) + ITEM["Potion 7"](j)
            check("digest(array)" + w, node.call("Ops_arr", arr(j)), sha(arr(False)))
        plain = u(3) + b"xyz"
        check("digest(plain)", node.call("Ops_plain", plain), sha(plain))
        for (n1, v1), (n2, v2) in itertools.product(ITEM.items(), repeat=2):
            check("%s == %s with junk" % (n1, n2), node.call("Ops_same", v1(False), v2(True)), bytes([n1 == n2]))
        # The box of an entry has the name that the frontend looks for
        for i, v in enumerate(ITEM.values()):
            key = b"\0" + v(False)
            check("put", node.call("Ops_put", v(True), u(i + 1), pay=2500 + 400 * (len(key) + 8), box=key), b"")
        for i, (n, v) in enumerate(ITEM.items()):
            for j in (False, True):
                check("get(%s)" % n, node.call("Ops_get", v(j), box=b"\0" + v(False)), u(i + 1))
        # A value of a variant that does not exist is refused when it arrives, so
        # a caller cannot store one that a later step has to hash
        for tag in (3, 255):
            for j in (False, True):
                bad = data(40, tag, b"", j)
                for name, args in (("Ops_item", [bad]), ("Ops_same", [bad, bad]), ("Ops_put", [bad, u(1)])):
                    count += 1
                    if node.call(name, *args) is not None:
                        failed += 1
                        print("FAIL %s takes variant %d" % (name, tag))
    finally:
        docker("rm", "-f", node.id)
    print("%d checks, %d failed" % (count, failed))
    sys.exit(1 if failed else 0)


main()
