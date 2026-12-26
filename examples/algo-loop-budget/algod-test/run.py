#!/usr/bin/env python3
"""Deploy build/ to an Algorand node in a container, and check that each API
runs within the budget that the compiler says it needs.

Needs Docker, and `make compile` first. The node is a private network that this
starts, publishes no ports, and is removed at the end.
"""

import base64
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


def read(name):
    with open(os.path.join(BUILD, name)) as h:
        return h.read()


# How many calls of the companion contract each API makes, for their budget
def companion_calls():
    info = re.search(r"companionInfo: (null|\{[^}]*\})", read("index.main.mjs"))[1]
    return None if info == "null" else {k: int(v) for k, v in re.findall(r"_api_Ops_([a-z]+)\d+: (\d+)", info)}


def test(node, calls):
    sh = lambda script, **kw: docker("exec", "-i", "-u", "algorand", "-w", "/tmp", node, "bash", "-c", script, **kw)
    # Using `goal` while the network is being made can stop it
    for _ in range(120):
        r = docker("logs", node)
        if "Successfully started an Algorand node" in r.stdout + r.stderr:
            break
        time.sleep(0.5)
    acct = re.search(r"\b[A-Z2-7]{58}\b", sh("goal account list").stdout)[0]
    teal = read("index.main.appApproval.teal")
    sh("cat > Approval.teal", input=teal)
    sh("cat > Clear.teal", input=read("index.main.appClear.teal"))
    r = sh(
        "goal app create --creator %s --approval-prog Approval.teal --clear-prog Clear.teal"
        " --global-byteslices 1 --global-ints 0 --local-byteslices 0 --local-ints 0 --extra-pages 1" % acct
    )
    app = re.search(r"app index (\d+)", r.stdout)[1]
    addr = re.search(r"Application account:\s+(\w+)", sh("goal app info --app-id " + app).stdout)[1]
    m = re.search(r"pushbytess (.*)\n(?:.*\n){1,2}?match (.*)", teal)
    sel = {
        re.match(r"Ops_[a-z]+|_reachp_\d+", name)[0]: base64.b64decode(s)
        for s, name in zip(re.findall(r"base64\((.*?)\)", m[1]), m[2].split("//")[0].split())
    }

    # What the transactions of the call say, and why it was refused if it was
    def call(name, arg, extra, pay=0, companion=None):
        r = sh(
            "set -e; rm -f *.tx *.rej;"
            "goal clerk send -f {a} -t {addr} -a {pay} -o p.tx;"
            "goal app call --app-id {app} -f {a} --fee {fee} {foreign} --app-arg b64:{sel} --app-arg b64:{arg} -o a.tx;"
            "cat p.tx a.tx > g.tx; goal clerk group -i g.tx -o gg.tx; goal clerk sign -i gg.tx -o s.tx;"
            "goal clerk rawsend -f s.tx".format(
                a=acct,
                addr=addr,
                pay=pay,
                app=app,
                fee=1000 * (1 + extra),
                foreign="--foreign-app %d" % companion if companion else "",
                sel=base64.b64encode(sel[name]).decode(),
                arg=base64.b64encode(arg).decode(),
            )
        )
        txids = re.findall(r"Transaction (\w+) committed", r.stdout)
        if len(txids) != 2:
            why = re.search(r"logic eval error: (.*)", r.stdout + r.stderr)
            return None, why[1] if why else r.stdout + r.stderr
        get = (
            'curl -s -H "X-Algo-API-Token: $(cat $ALGORAND_DATA/algod.token)"'
            " http://localhost:8080/v2/transactions/pending/"
        )
        return [json.loads(sh(get + t).stdout) for t in txids], None

    has = calls is not None
    txs, why = call("_reachp_0", bytes(8), extra=int(has), pay=200000 if has else 100000)
    if txs is None:
        sys.exit("not deployed: " + why)
    inner = [i["application-index"] for t in txs for i in t.get("inner-txns", [])]
    failed = 0
    for name, size in (("small", 2), ("five", 5), ("long", 24), ("nested", 20)):
        extra = (calls or {}).get(name, 0)
        arg = b"".join(i.to_bytes(32, "big") for i in range(1, size + 1))
        txs, why = call("Ops_" + name, arg, extra, companion=inner[0] if has else None)
        want = 5 * sum(range(1, size + 1))
        logs = [base64.b64decode(x) for t in txs or [] for x in t.get("logs", [])]
        got = [int.from_bytes(x[4:], "big") for x in logs if x[:4] == bytes.fromhex("151f7c75")]
        ok = got == [want]
        failed += not ok
        print("%s %s, with budget from %d more calls: %s" % ("ok  " if ok else "FAIL", name, extra, why or got))
    return failed


def main():
    calls = companion_calls()
    r = docker("run", "-d", "-e", "DEV_MODE=1", "-e", "START_KMD=1", IMAGE)
    if r.returncode:
        sys.exit("cannot start the node: " + r.stderr)
    node = r.stdout.strip()
    try:
        failed = test(node, calls)
    finally:
        docker("rm", "-f", node)
    sys.exit(1 if failed else 0)


main()
