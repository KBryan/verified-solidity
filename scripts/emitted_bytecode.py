#!/usr/bin/env python3
"""emitted_bytecode: make Foundry deploy the bytecode that a report is about.

usage: scripts/emitted_bytecode.py WORK NAME=FILE.sol...

`forge` compiles an emitted contract with settings of its own, so its bytecode
is not the one whose digest is in verify.json. This compiles FILE.sol with the
settings in the report next to it, makes sure that the creation code has the
digest in `vr_outputs`, and puts it in WORK/out/NAME.sol/ReachContract.json,
where `vm.getCode("NAME.sol:ReachContract")` finds it. Run `forge build` in WORK
first, and `forge test` after it.

Needs `solc`, in the version that the report names.
"""

import concurrent.futures
import functools
import hashlib
import json
import os
import subprocess
import sys


class Mismatch(Exception):
    """This is not the contract that the report is about."""


def digest(data):
    return hashlib.sha256(data).hexdigest()


def read(path):
    with open(path, "rb") as f:
        return f.read()


@functools.lru_cache(maxsize=None)
def compile_with(source, settings):
    """What solc makes of the source, with settings as a report has them."""
    request = {
        "language": "Solidity",
        "sources": {"emitted.sol": {"content": source}},
        "settings": dict(json.loads(settings), outputSelection={"*": {"*": [
            "abi", "evm.bytecode.object", "evm.deployedBytecode.object", "evm.deployedBytecode.immutableReferences"]}}),
    }
    r = subprocess.run(["solc", "--standard-json"], input=json.dumps(request), stdout=subprocess.PIPE,
                       stderr=subprocess.PIPE, universal_newlines=True, timeout=300)
    out = json.loads(r.stdout or "{}")
    errors = [e["formattedMessage"] for e in out.get("errors", []) if e["severity"] == "error"]
    if errors or "contracts" not in out:
        raise Mismatch("solc: " + ("\n".join(errors) or r.stderr))
    return out["contracts"]["emitted.sol"]["ReachContract"]


def emitted(sol):
    """The contract in an emitted file, compiled as the report next to it says.
    Raises Mismatch unless the file and the bytecode are those of the report."""
    report = json.loads(read(sol[:-len(".sol")] + ".verify.json"))
    if not report["vr_verified"] or not report["vr_outputs"]:
        raise Mismatch("the report does not say that it is verified: " + sol)
    source = read(sol)
    digests = {f["file"]: f["sha256"] for f in report["vr_outputs"]["files"]}
    if digests.get(os.path.basename(sol)) != digest(source):
        raise Mismatch("not the file that the report is about: " + sol)
    contract = compile_with(source.decode("utf-8"), json.dumps(report["vr_solc"]["settings"], sort_keys=True))
    if digest(bytes.fromhex(contract["evm"]["bytecode"]["object"])) != report["vr_outputs"]["creationCode"]["sha256"]:
        raise Mismatch("solc gives other bytecode than the report has: " + sol)
    return contract


def put(work, name, sol):
    path = os.path.join(work, "out", name + ".sol", "ReachContract.json")
    artifact = json.loads(read(path))
    artifact["bytecode"]["object"] = "0x" + emitted(sol)["evm"]["bytecode"]["object"]
    with open(path, "w") as f:
        json.dump(artifact, f)


def put_all(work, sols):
    """For {name: file}. Compiles a few at a time."""
    with concurrent.futures.ThreadPoolExecutor(min(6, os.cpu_count() or 2)) as pool:
        list(pool.map(lambda x: put(work, *x), sols.items()))


def main(args):
    if len(args) < 2 or not all("=" in a for a in args[1:]):
        print(__doc__)
        return 2
    try:
        put_all(args[0], dict(a.split("=", 1) for a in args[1:]))
    except (Mismatch, OSError, KeyError, ValueError, subprocess.SubprocessError) as e:
        print("emitted_bytecode: %s" % e, file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
