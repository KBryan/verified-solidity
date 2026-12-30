#!/usr/bin/env python3
"""Run the participant of build/ with js/stdlib against an Algorand node in a
container, and check the shifts that it and the contract compute.

Needs Docker, Node.js and npm, and `make compile` first. The node is a private
network that this starts. Its ports are only open to this computer, and it is
removed at the end.
"""

import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
import time
import urllib.request

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.join(HERE, "..", "..", "..")
BACKEND = os.path.join(HERE, "..", "build", "index.main.mjs")

# `make expand` generates these two files of the library
GENERATED = {
    "version.ts": "export const VERSION: string = 'test';\n",
    "stdlib_sol.ts": "const c = { abi: [], bin: '', evm: {} };\n"
    "const s: any = { contracts: { 'sol/stdlib.sol:ReachToken': c, 'sol/stdlib.sol:IERC20': c } };\n"
    "export default s;\n",
}


def run(*args, **kw):
    r = subprocess.run(args, capture_output=True, text=True, **kw)
    if r.returncode:
        sys.exit("%s failed:\n%s%s" % (" ".join(args[:3]), r.stdout, r.stderr))
    return r.stdout.strip()


def shl(bits, x, n):
    return (x << n) % (1 << bits) if n < bits else 0


def shr(bits, x, n):
    return x >> n if n < bits else 0


# What the participant gets: a UInt and an amount, a UInt256 and an amount
def cases():
    x, y = 0xF123456789ABCDEF, (0xF123456789ABCDEF << 192) + 0xFEDCBA9876543211
    ns = [0, 1, 8, 63, 64, 65, 255, 256, 2**63, 2**64 - 1]
    ms = [0, 1, 8, 64, 200, 255, 256, 257, 2**64, 2**256 - 1]
    yield from ((x, n, y, m) for n, m in zip(ns, ms))
    yield 2**64 - 1, 63, 2**256 - 1, 255
    yield 0, 64, 0, 256
    yield 1, 63, 1, 255


def answer(x, n, y, m):
    return [shl(64, x, n), shr(64, x, n), shl(256, y, m), shr(256, y, m)]


# The library as one file, made from the source in this repository
def bundle(tmp):
    for f in "package.json", "package-lock.json", "run.mjs":
        shutil.copy(os.path.join(HERE, f), tmp)
    ts = os.path.join(tmp, "ts")
    shutil.copytree(os.path.join(ROOT, "js", "stdlib", "ts"), ts)
    for name, text in GENERATED.items():
        with open(os.path.join(ts, name), "w") as h:
            h.write(text)
    run("npm", "ci", "--ignore-scripts", "--no-audit", "--no-fund", cwd=tmp)
    out = os.path.join(tmp, "stdlib.cjs")
    esbuild = os.path.join(tmp, "node_modules", ".bin", "esbuild")
    run(esbuild, os.path.join(ts, "loader.ts"), "--bundle", "--platform=node", "--format=cjs", "--log-level=error", "--outfile=" + out)
    return out


# The ports of the node, when it and its indexer answer
def ports(node):
    algod, indexer = (run("docker", "port", node, p).splitlines()[0].rsplit(":", 1)[1] for p in ("4180", "8980"))
    for _ in range(120):
        try:
            with urllib.request.urlopen("http://127.0.0.1:%s/health" % indexer, timeout=2) as r:
                if json.load(r).get("db-available"):
                    return algod, indexer
        except (OSError, ValueError):
            pass
        time.sleep(0.5)
    sys.exit("the node did not start:\n" + run("docker", "logs", "--tail", "40", node))


def test(tmp, lib, node):
    algod, indexer = ports(node)
    env = json.dumps(
        {
            "REACH_CONNECTOR_MODE": "ALGO-devnet",
            "REACH_ISOLATED_NETWORK": "1",
            "ALGO_SERVER": "http://127.0.0.1",
            "ALGO_PORT": algod,
            "ALGO_INDEXER_SERVER": "http://127.0.0.1",
            "ALGO_INDEXER_PORT": indexer,
        }
    )

    def participant(backend, args):
        given = os.path.join(tmp, "cases.json")
        with open(given, "w") as h:
            json.dump([[str(x) for x in a] for a in args], h)
        out = run("node", os.path.join(tmp, "run.mjs"), lib, backend, env, given, timeout=600)
        got = [json.loads(line) for line in out.splitlines() if line.startswith("{")]
        if len(got) != len(args):
            sys.exit("%d of %d runs gave an answer:\n%s" % (len(got), len(args), out))
        return got

    with open(BACKEND) as h:
        js = h.read()
    backend = os.path.join(tmp, "index.main.mjs")
    shutil.copy(BACKEND, backend)
    failed = 0
    given = list(cases())
    for args, got in zip(given, participant(backend, given)):
        ok = not got["error"] and got["saw"] == [str(x) for x in answer(*args)]
        failed += not ok
        print("%s %s: %s" % ("ok  " if ok else "FAIL", args, got["error"] or got["saw"]))

    # The contract has to notice a wrong shift: both the participant and its
    # simulation of the contract use the changed code, so only the node can.
    for name in "lsh", "rsh", "lsh256", "rsh256":
        wrong, n = re.subn(r"stdlib\.%s\((\w+, \w+)\)" % name, r"stdlib.%s(\1).add(1)" % name, js)
        if not n:
            sys.exit("the JavaScript does not use stdlib.%s" % name)
        backend = os.path.join(tmp, "wrong-%s.mjs" % name)
        with open(backend, "w") as h:
            h.write(wrong)
        [got] = participant(backend, given[:1])
        ok = "logic eval error: assert failed" in (got["error"] or "")
        failed += not ok
        print("%s a wrong %s: %s" % ("ok  " if ok else "FAIL", name, "refused" if ok else got["error"] or got["saw"]))
    return failed


def main():
    image = run(
        os.path.join(ROOT, "scripts", "goal-devnet"), env={**os.environ, "REACH_GOAL_PRINT_IMAGE": "1"}
    )
    with tempfile.TemporaryDirectory() as tmp:
        lib = bundle(tmp)
        node = run("docker", "run", "-d", "-p", "127.0.0.1::4180", "-p", "127.0.0.1::8980", image)
        try:
            failed = test(tmp, lib, node)
        finally:
            subprocess.run(["docker", "rm", "-f", "-v", node], capture_output=True)
    sys.exit(1 if failed else 0)


main()
