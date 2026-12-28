#!/usr/bin/env python3
"""check-verum-hunt-pairs: does verum-hunt.py notice mistakes that are known?

usage: scripts/check-verum-hunt-pairs.py [--accept] [NAME...]

Deploys the contracts of research/verum/evidence/solidity-tools/contracts to a
local chain, each with a mistake (Bad.sol) and without it (Good.sol), and
compares both with the program of the same name in examples/verum. The adapters
are in research/verum/evidence/hunt/pairs, and PROTOCOL.md there says what
counts as found, missed and a false alarm.

The results must be those in results.json; --accept rewrites it. With names,
only those pairs are run, and nothing is compared with results.json.

Needs what verum-hunt.py needs, and `anvil`. Uses no public network. JOBS is how
many hunts run at once (default 4).
"""

import concurrent.futures
import contextlib
import json
import os
import shutil
import socket
import subprocess
import sys
import tempfile
import time

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
HERE = os.path.join(ROOT, "research", "verum", "evidence", "hunt")
CONTRACTS = os.path.join(ROOT, "research", "verum", "evidence", "solidity-tools", "contracts")
MULTISIG = os.path.join(ROOT, "examples", "verum-hunt", "10-multisig-treasury")
RESULTS = os.path.join(HERE, "results.json")
TOOL = os.path.join(ROOT, "scripts", "verum-hunt.py")
# Anvil's first development account; its key is public.
KEY = "0xac0974bec39a17e36ba4a6b4d238ff944bacb478cbed5efcae784d7bf4f2ff80"
A, B, C = ("0x%040x" % n for n in (0xA11CE, 0xB0B, 0xCA401))
# The deadlines in the adapters are 100 and 110.
BLOCK = 95

# What the constructors take, and the ether they are paid. `None`: not deployed.
SETUP = {
    "02-calculator": ((), 0),
    "03-health": ((), 0),
    "04-inventory": ((), 0),
    "05-coin-toss": (("commitment(uint256,bool) 777 true", 100, 110), 50),
    "06-rock-paper-scissors": (("commitment(uint256,uint256) 777 1", 100, 110), 50),
    "07-merchant-shop": ((3, 3), 0),
    "08-escrow": ((B, 100), 50),
    "09-auction": ((5, 100), 0),
    "10-multisig-treasury": ((A, B, C), 0),
    "11-village-granary": ((), 0),
    "12-agent-coordination": ((A, B, 10, 100), 20),
    "merchant-treasury": ((), 0),
}
# The table in PROTOCOL.md: what shows the mistake.
SHOWS = {
    "02-calculator": ("average(uint256,uint256)", "only-model-accepts"),
    "03-health": ("drink(uint256)", "different-answer"),
    "04-inventory": ("points()", "different-answer"),
    "06-rock-paper-scissors": ("open(uint256,uint256)", "paid-differently"),
    "08-escrow": ("expire()", "paid-differently"),
    "09-auction": ("bid()", "paid-differently"),
    "10-multisig-treasury": ("approve(uint256,address,uint256)", "only-target-accepts"),
    "12-agent-coordination": ("execute()", "only-target-accepts"),
}
# The mistake is in something that the model does not have.
NOT_COMPARABLE = {
    "05-coin-toss": "Bad.sol settles in play(), and has no open()",
    "11-village-granary": "the mistake is in ration(), which the model does not have",
}


def sh(*cmd):
    r = subprocess.run(cmd, stdout=subprocess.PIPE, stderr=subprocess.PIPE, universal_newlines=True)
    if r.returncode:
        raise RuntimeError("%s: %s" % (cmd[:2], r.stderr[-800:]))
    return r.stdout.strip()


def which(pair):
    # Bad.sol of 05 lacks functions that the adapter calls.
    return ("Good",) if pair == "05-coin-toss" else ("Bad", "Good")


def deploy(pair, twin, rpc, work):
    args, value = SETUP[pair]
    args = [str(a) for a in args]
    if args and args[0].startswith("commitment"):
        sig, *values = args[0][len("commitment"):].split()
        args[0] = sh("cast", "keccak", sh("cast", "abi-encode", "f" + sig, *values))
    path = os.path.join(work, "deploy", "src", pair, twin + ".sol")
    os.makedirs(os.path.dirname(path), exist_ok=True)
    shutil.copy(os.path.join(CONTRACTS, pair, twin + ".sol"), path)
    with open(path) as f:
        name = f.read().split("\ncontract ", 1)[1].split()[0]
    out = sh("forge", "create", "src/%s/%s.sol:%s" % (pair, twin, name), "--root", os.path.join(work, "deploy"),
             "--rpc-url", rpc, "--private-key", KEY, "--broadcast", "--value", str(value),
             *(["--constructor-args"] + args if args else []))
    return next(ln.split()[-1] for ln in out.splitlines() if ln.startswith("Deployed to:"))


def file_of(pair):
    return MULTISIG + "/good.json" if pair == "10-multisig-treasury" else os.path.join(HERE, "pairs", pair, "hunt.json")


def run(name, path, address, block, rpc, work, seed=None):
    """Runs the hunt in `path` on another target. Gives what is to be recorded, and all that it said."""
    d = os.path.join(work, name)
    os.mkdir(d)
    home = os.path.dirname(path)
    with open(path) as f:
        hunt = json.load(f)
    for k in ("model", "adapter"):
        hunt[k] = os.path.join(home, hunt[k])
    hunt.update(target={"chainId": 31337, "address": address, "block": block}, authority={"kind": "fixture"})
    path = os.path.join(d, "hunt.json")
    with open(path, "w") as f:
        json.dump(hunt, f)
    env = {k: v for k, v in os.environ.items() if k not in ("SEED", "SEQUENCES", "CALLS")}
    if seed:
        env["SEED"] = seed
    r = subprocess.run([sys.executable, TOOL, "run", path, os.path.join(d, "out")], stdout=subprocess.PIPE,
                       stderr=subprocess.STDOUT, universal_newlines=True, env=dict(env, VERUM_HUNT_RPC_URL=rpc))
    report = os.path.join(d, "out", "report.json")
    if not os.path.exists(report):
        return {"status": r.stdout.split(":")[0]}, r.stdout
    with open(report) as f:
        rep = json.load(f)
    return {
        "status": rep["status"],
        "differences": [{"function": x["function"], "kind": x["kind"], "when": x["when"], "calls": len(x["calls"]),
                         "usesPrivileged": x["usesPrivileged"]} for x in rep["differences"]],
        "accepted": [{"function": x["function"], "kind": x["kind"], "when": x.get("when"), "times": x["times"]}
                     for x in rep["accepted"]],
        "ignored": sorted(rep["notCompared"]["ignored"]),
        "skipped": sum(rep["notCompared"]["skipped"].values()),
        "acceptedByBoth": {n: x["accepted"] for n, x in rep["compared"]["calls"].items()},
    }, r.stdout


def outcome(pair, twin, r):
    if twin == "Good":
        return {"no-difference-found": "agrees", "difference": "false alarm"}.get(r["status"], r["status"])
    if pair in NOT_COMPARABLE:
        return "not comparable"
    if r["status"] == "difference":
        shown = SHOWS.get(pair) in [(x["function"], x["kind"]) for x in r["differences"]]
        return "found" if shown else "differs otherwise"
    if r["status"] == "no-difference-found":
        return "missed" if pair in SHOWS else "nothing to find"
    return r["status"]


@contextlib.contextmanager
def local_chain(*options):
    with socket.socket() as s:
        s.bind(("127.0.0.1", 0))
        port = str(s.getsockname()[1])
    rpc = "http://127.0.0.1:" + port
    anvil = subprocess.Popen(["anvil", "--silent", "--port", port, *options])
    try:
        for _ in range(120):
            if subprocess.run(["cast", "chain-id", "--rpc-url", rpc], stdout=subprocess.DEVNULL,
                              stderr=subprocess.DEVNULL).returncode == 0:
                break
            time.sleep(0.25)
        yield rpc
    finally:
        anvil.kill()
        anvil.wait()


def main():
    names = [a for a in sys.argv[1:] if a != "--accept"]
    if any(a.startswith("-") for a in names) or (names and "--accept" in sys.argv):
        sys.exit(__doc__)
    pairs = [p for p in SETUP if not names or p in names]
    if len(pairs) < len(names):
        sys.exit("there is no such pair")
    with tempfile.TemporaryDirectory(prefix="verum-hunt-pairs.") as work, local_chain() as rpc:
        at = {(p, t): deploy(p, t, rpc, work) for p in pairs for t in which(p)}
        sh("cast", "rpc", "anvil_mine", hex(BLOCK - int(sh("cast", "block-number", "--rpc-url", rpc))), "--rpc-url", rpc)
        with concurrent.futures.ThreadPoolExecutor(int(os.environ.get("JOBS", "4"))) as pool:
            done = dict(zip(at, pool.map(lambda k: run("-".join(k), file_of(k[0]), at[k], BLOCK, rpc, work), at)))
    got = {"01-hello": {"Bad": {"outcome": "does not compile"}}}
    for (p, t), (r, said) in done.items():
        got.setdefault(p, {})[t] = dict(r, outcome=outcome(p, t, r))
        if r["status"] not in ("difference", "no-difference-found") or names:
            print("%s, %s.sol:\n%s" % (p, t, said))
    for p in pairs:
        if p in NOT_COMPARABLE:
            got[p].setdefault("Bad", {"outcome": "not comparable"})["why"] = NOT_COMPARABLE[p]
    for p, r in got.items():
        print("%-24s Bad: %-18s Good: %s" % (p, r["Bad"]["outcome"], r.get("Good", {}).get("outcome", "")))
    if names:
        return 0
    if "--accept" in sys.argv:
        with open(RESULTS, "w") as f:
            json.dump(got, f, indent=1, sort_keys=True)
            f.write("\n")
        return 0
    with open(RESULTS) as f:
        if json.load(f) != got:
            print("the results are not those in results.json; see what changed with --accept")
            return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
