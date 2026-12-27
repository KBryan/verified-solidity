#!/usr/bin/env python3
"""check-verum-hunt-smartbugs: does verum-hunt.py notice mistakes in contracts
that others chose?

usage: scripts/check-verum-hunt-smartbugs.py [--accept] DATASET SOLCS [NAME...]

DATASET is a clone of https://github.com/smartbugs/smartbugs-curated at the
commit below, which is not copied here because its contracts keep their
authors' licences. SOLCS is a directory for old versions of solc, which are
fetched from binaries.soliditylang.org into it, and checked, if they are missing.

Deploys the contracts to a local chain and compares each with its port in
research/verum/evidence/smartbugs/ports. The adapters are in
research/verum/evidence/hunt/smartbugs, and the second part of PROTOCOL.md there
says what counts as found. Where a difference is expected, the contract is also
compared with the lines in FIXES changed, to look for false alarms.

The results must be those in results-smartbugs.json; --accept rewrites it. With
names, only those are run, and nothing is compared.

Not run in CI, because it fetches things. Needs what verum-hunt.py needs,
`anvil` and `curl`. JOBS is how many hunts run at once (default 4).
"""

import concurrent.futures
import hashlib
import importlib.util
import json
import os
import platform
import subprocess
import sys
import tempfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
spec = importlib.util.spec_from_file_location("pairs", os.path.join(ROOT, "scripts", "check-verum-hunt-pairs.py"))
pairs = importlib.util.module_from_spec(spec)
spec.loader.exec_module(pairs)
sh = pairs.sh

HUNTS = os.path.join(pairs.HERE, "smartbugs")
RESULTS = os.path.join(pairs.HERE, "results-smartbugs.json")
COMMIT = "230e649123477eff332742a59a1c7cc6dc286cab"
BLOCK = 60
# A little before 2019, which is when the crowdsale ends.
TIME = 1546300000
INSIDE = "from inside"

# Path in dataset/, its contract, the arguments, and the calls that set it up.
# {log} is a LogFile, from the same source as the contract that needs it.
TARGETS = {
    "access_control-constructor_name": ("access_control/incorrect_constructor_name2.sol", "Missing", "", []),
    "access_control-multiowned": ("access_control/multiowned_vulnerable.sol", "TestContract", "", []),
    "arithmetic-mapping": ("arithmetic/integer_overflow_mapping_sym_1.sol", "IntegerOverflowMappingSym1", "", []),
    "arithmetic-multitx": ("arithmetic/integer_overflow_multitx_onefunc_feasible.sol",
                           "IntegerOverflowMultiTxOneFuncFeasible", "", []),
    "denial_of_service-auction": ("denial_of_service/auction.sol", "DosAuction", "", []),
    "front_running-erc20": ("front_running/ERC20.sol", "ERC20", "%064x" % 1000, []),
    "front_running-reward": ("front_running/eth_tx_order_dependence_minimal.sol", "EthTxOrderDependenceMinimal", "", []),
    "reentrancy-private_eth_cell": ("reentrancy/0x4e73b32ed6c35f570686b89848e5f39f20ecc106.sol", "PRIVATE_ETH_CELL", "",
                                    [("SetMinSum(uint256)", "1"), ("SetLogFile(address)", "{log}"), ("Initialized()",)]),
    "reentrancy-token_bank": ("reentrancy/0x627fa62ccbb1c1b04ffaecd72a53e37fc0e17839.sol", "TokenBank", "",
                              [("initTokenBank()",)]),
    "short_addresses-token": ("short_addresses/short_address_example.sol", "MyToken", "", []),
    "time_manipulation-crowdsale": ("time_manipulation/timed_crowdsale.sol", "TimedCrowdsale", "", []),
    "time_manipulation-lottopollo": ("time_manipulation/lottopollo.sol", "lottopollo", "", []),
    "unchecked_low_level_calls-block_reward": (
        "unchecked_low_level_calls/0xf2570186500a46986f3139f65afedc2afe4f445d.sol", "RealOldFuckMaker", "", []),
}
# What makes the mistake go away: each text is there once, and is replaced.
FIXES = {
    "access_control-constructor_name": [
        ("address private owner;", "address private owner = msg.sender; address private deployer = msg.sender;"),
        ("owner = msg.sender;\n    }", "require(msg.sender == deployer); owner = msg.sender;\n    }")],
    "access_control-multiowned": [("function newOwner(address _owner) external", "function newOwner(address _owner) onlyOwner external")],
    "arithmetic-mapping": [("map[k] -= v;", "require(v <= map[k]); map[k] -= v;")],
    "arithmetic-multitx": [("count -= input;", "require(input <= count); count -= input;")],
    "reentrancy-private_eth_cell": [
        ("if(msg.sender.call.value(_am)())", "balances[msg.sender]-=_am; require(msg.sender.call.value(_am)());"),
        ("                balances[msg.sender]-=_am;\n", "")],
    "reentrancy-token_bank": [
        ("if(msg.value>MinDeposit)", "require(msg.value>MinDeposit);"),
        ("if(_addr.call.value(_wei)())",
         "require(Holders[_addr]>=_wei); Holders[_addr]-=_wei; require(_addr.call.value(_wei)());"),
        ("                Holders[_addr]-=_wei;\n", "")],
    "time_manipulation-lottopollo": [
        ("function draw(uint seed){", "function draw(uint seed) payable {"),
        ("address leader;", "address leader = msg.sender;"), ("uint    timestamp;", "uint    timestamp = now;"),
        ("if ( rand> 0 && now - rand > 24 hours ) {", "if ( now - timestamp > 24 hours ) {")],
    "unchecked_low_level_calls-block_reward": [
        ('fuck.call(bytes4(sha3("giveBlockReward()")));', 'require(fuck.call(bytes4(sha3("giveBlockReward()"))));')],
}
# From PROTOCOL.md: what shows the mistake that the label is about.
SHOWS = {
    "access_control-constructor_name": ("missing()", "only-target-accepts", ""),
    "access_control-multiowned": ("newOwner(address)", "only-target-accepts", ""),
    "arithmetic-mapping": ("init(uint256,uint256)", "only-target-accepts", ""),
    "arithmetic-multitx": ("run(uint256)", "only-target-accepts", ""),
    "reentrancy-private_eth_cell": ("Collect(uint256)", "only-target-accepts", INSIDE),
    "reentrancy-token_bank": ("WithdrawToHolder(address,uint256)", "only-target-accepts", INSIDE),
    "unchecked_low_level_calls-block_reward": ("makeOldFucks(uint32)", "only-target-accepts", ""),
}
NOT_RUN = {
    "bad_randomness-guess": "not comparable: the answer can be computed, and no call shows that",
    "bad_randomness-old_blockhash": "no model",
    "denial_of_service-dos_number": "not comparable: the model has no loop",
    "other-crypto_roulette": "not comparable: the two draw other numbers",
    "other-open_address_lottery": "not comparable: the two draw other numbers",
    "unchecked_low_level_calls-homey_jar": "not comparable: the model has no Command",
}
# What block_reward calls, at the address in its source.
REWARD = "0xc63e7b1DEcE63A77eD7E4Aeef5efb3b05C81438D"
REWARD_SOURCE = "contract Reward { function giveBlockReward() public { require(block.number % 2 == 0); } }"


def compiler(version, solcs):
    """The solc of that version, whose hash is the one in the list next to it."""
    system = {"Darwin": "macosx-amd64", "Linux": "linux-amd64"}[platform.system()]
    path = os.path.join(solcs, "solc-" + version)
    if not os.path.exists(path):
        os.makedirs(solcs, exist_ok=True)
        base = "https://binaries.soliditylang.org/%s/" % system
        builds = json.loads(sh("curl", "-fsS", base + "list.json"))["builds"]
        build = next(b for b in builds if b["version"] == version and "prerelease" not in b)
        sh("curl", "-fsS", "-o", path + ".part", base + build["path"])
        with open(path + ".part", "rb") as f:
            if "0x" + hashlib.sha256(f.read()).hexdigest() != build["sha256"]:
                raise RuntimeError("solc %s is not what the list says" % version)
        os.chmod(path + ".part", 0o755)
        os.replace(path + ".part", path)
    return path


def compile_(solc, source, contract, runtime=False):
    r = subprocess.run([solc, "--combined-json", "bin,bin-runtime", "-"], input=source, stdout=subprocess.PIPE,
                       stderr=subprocess.PIPE, universal_newlines=True)
    if r.returncode:
        raise RuntimeError("%s: %s" % (contract, r.stderr[-800:]))
    found = {k.split(":")[-1]: v for k, v in json.loads(r.stdout)["contracts"].items()}
    return "0x" + found[contract]["bin-runtime" if runtime else "bin"]


def main():
    args = [a for a in sys.argv[1:] if a != "--accept"]
    accept, names = "--accept" in sys.argv, args[2:]
    if len(args) < 2 or any(a.startswith("-") for a in args) or (names and accept) or set(names) - set(TARGETS):
        sys.exit(__doc__)
    dataset, solcs = map(os.path.abspath, args[:2])
    if sh("git", "-C", dataset, "rev-parse", "HEAD") != COMMIT or sh("git", "-C", dataset, "status", "--porcelain"):
        sys.exit("%s is not a clean clone at %s" % (dataset, COMMIT))
    with open(os.path.join(dataset, "vulnerabilities.json")) as f:
        versions = {v["path"]: v["pragma"] for v in json.load(f)}

    with tempfile.TemporaryDirectory(prefix="verum-hunt-smartbugs.") as work, \
            pairs.local_chain("--timestamp", str(TIME)) as rpc:

        def deploy(code):
            r = json.loads(sh("cast", "send", "--json", "--rpc-url", rpc, "--private-key", pairs.KEY, "--create", code))
            if int(r["status"], 16) != 1:
                raise RuntimeError("could not be deployed")
            return r["contractAddress"]

        at = {}
        for name in names or TARGETS:
            path, contract, ctor, calls = TARGETS[name]
            version = versions["dataset/" + path]
            solc = compiler("0.4.11" if tuple(map(int, version.split("."))) < (0, 4, 11) else version, solcs)
            with open(os.path.join(dataset, "dataset", path)) as f:
                original = f.read().replace("\r\n", "\n")
            sources = {"Original": original}
            if name in FIXES:
                fixed = original
                for a, b in FIXES[name]:
                    if fixed.count(a) != 1:
                        raise RuntimeError("%s: %r is there %d times" % (name, a, fixed.count(a)))
                    fixed = fixed.replace(a, b)
                sources["Corrected"] = fixed
            for twin, source in sources.items():
                at[name, twin] = a = deploy(compile_(solc, source, contract) + ctor)
                log = deploy(compile_(solc, source, "LogFile")) if any("{log}" in c for c in calls) else None
                for sig, *values in calls:
                    sh("cast", "send", a, sig, *[log if v == "{log}" else v for v in values],
                       "--rpc-url", rpc, "--private-key", pairs.KEY)
        sh("cast", "rpc", "anvil_setCode", REWARD,
           compile_(compiler("0.4.25", solcs), REWARD_SOURCE, "Reward", runtime=True), "--rpc-url", rpc)
        now = int(sh("cast", "block-number", "--rpc-url", rpc))
        if now >= BLOCK:
            raise RuntimeError("the set-up took %d blocks" % now)
        sh("cast", "rpc", "anvil_mine", hex(BLOCK - now), "--rpc-url", rpc)
        with concurrent.futures.ThreadPoolExecutor(int(os.environ.get("JOBS", "4"))) as pool:
            done = dict(zip(at, pool.map(lambda k: pairs.run(
                "-".join(k), os.path.join(HUNTS, k[0], "hunt.json"), at[k], BLOCK, rpc, work), at)))

    got = {} if names else {n: {"Original": {"outcome": why.split(":")[0], "why": why}} for n, why in NOT_RUN.items()}
    for (n, twin), (r, said) in done.items():
        differs = [(x["function"], x["kind"], x["when"]) for x in r.get("differences", [])]
        if r["status"] not in ("difference", "no-difference-found"):
            o = r["status"]
        elif twin == "Corrected":
            o = "false alarm" if differs else "agrees"
        else:
            o = "missed" if not differs else "found" if SHOWS.get(n) in differs else "differs otherwise"
        got.setdefault(n, {})[twin] = dict(r, outcome=o)
        if names or r["status"] not in ("difference", "no-difference-found"):
            print("%s, %s:\n%s" % (n, twin, said))
    for n, r in sorted(got.items()):
        print("%-40s %-18s %s" % (n, r["Original"]["outcome"], r.get("Corrected", {}).get("outcome", "")))
    if names:
        return 0
    if accept:
        with open(RESULTS, "w") as f:
            json.dump(got, f, indent=1, sort_keys=True)
            f.write("\n")
        return 0
    with open(RESULTS) as f:
        if json.load(f) != got:
            print("the results are not those in results-smartbugs.json; see what changed with --accept")
            return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
