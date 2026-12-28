#!/usr/bin/env python3
"""check-mainnet-readiness: what evidence is there for the reference contracts?

usage: scripts/check-mainnet-readiness.py [OUTDIR]
       scripts/check-mainnet-readiness.py --evidence REPORT.verify.json
       scripts/check-mainnet-readiness.py --self-test

research/verum/mainnet/contracts.json names six contracts, what each must do,
and how that is known. For each, this compiles the program twice, in two clean
folders and without the cache, and checks what the compiler says against what
is there: the digests, the bytecode as `solc` makes it from the report, the
claims, the tests on exactly that bytecode, a comparison with the reference
interpreter, and a deployment on local chains. Nothing leaves this computer.

OUTDIR (default: a temporary folder) gets readiness.json. Each contract is

  BLOCKED            a check failed
  RESEARCH_ONLY      something could not be checked
  TESTNET_READY      all checks passed, but the compiler is not a release that
                     has the corrections in the manifest, or nobody independent
                     has reviewed that compiler and this contract
  MAINNET_CANDIDATE  all checks passed, with such a release and such a review

These are engineering assessments. None is an audit, an approval, or a promise
that money is safe. A person adds a review to `independentReviews` in the
manifest, and it counts for one commit of the compiler and one source:
  {"contract": "escrow", "reviewer": "...", "date": "...", "report": "URL",
   "compilerCommit": "...", "inputs": {"index.verum": "SHA-256"}}

--evidence says, for the output of any `reachc --sol`, which apps it deploys and
which companions it uses, what is proved and assumed of each, and whether the
reports, the Solidity and the bytecode belong together. That the solver's cache
was on is said, and is wrong only if an answer came from it.

Exit codes: 0, no contract is BLOCKED or RESEARCH_ONLY; 1, one is BLOCKED;
2, wrong use; 3, one is RESEARCH_ONLY, or --evidence could not be tried. For
--evidence: 0, it belongs together and is verified; 1, it does not, or is not.
Uses `reachc` and `verum-interp` from PATH, or from REACHC and INTERP. Needs
`z3`, `solc`, `forge` and `anvil`.
"""

import argparse
import concurrent.futures
import copy
import glob
import importlib.util
import json
import os
import platform
import re
import shutil
import socket
import subprocess
import sys
import tempfile
import time
import urllib.request

import emitted_bytecode

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
MANIFEST = os.path.join(ROOT, "research", "verum", "mainnet", "contracts.json")
PLAY = os.path.join(ROOT, "examples", "verum", "foundry-test", "test")
PASS, FAIL, UNKNOWN = "pass", "fail", "unknown"
RESULTS = ["BLOCKED", "RESEARCH_ONLY", "TESTNET_READY", "MAINNET_CANDIDATE"]
NOTICE = "An engineering assessment. It is not an independent audit, a production approval, or a guarantee of financial safety."
MAX_RUNTIME, MAX_INITCODE = 24576, 49152  # EIP-170 and EIP-3860
TOML = """[profile.default]
src = "src"
test = "test"
out = "out"
evm_version = "paris"
via_ir = true
optimizer = true
fs_permissions = [{ access = "read", path = "./" }]
"""


def run(cmd, **kw):
    return subprocess.run(cmd, stdout=subprocess.PIPE, stderr=subprocess.PIPE, universal_newlines=True, timeout=600, **kw)


def read_json(path):
    with open(path) as f:
        return json.load(f)


# What the gates decide. They only look at what was collected, so --self-test
# can change it and see that each notices.

def gate_verification(e):
    return proved(e["report"]) + cache_on(e["report"])


def cache_on(r):
    """Stricter than `proved`: nobody has to trust the count of hits."""
    return ["answers of an earlier run may have been used"] if r["vr_cache"]["enabled"] else []


def proved(r):
    bad = []
    if not (r["vr_verified"] and r["vr_verifyArithmetic"] and r["vr_theoremCount"] > 0):
        bad.append("the report does not say that it is verified, with arithmetic")
    if r["vr_failed"] or r["vr_timedOut"] or r["vr_failures"]:
        bad.append("claims failed or were undecided")
    not_proved = [o for o in r["vr_obligations"] if o["status"] != "proved"]
    if not_proved:
        bad.append("%d claims are not proved" % len(not_proved))
    if sum(o["count"] for o in r["vr_obligations"]) != r["vr_theoremCount"] or r["vr_succeeded"] != r["vr_theoremCount"]:
        bad.append("the claims do not add up")
    if len(r["vr_modes"]) < 2:
        bad.append("it was not verified for honest and for dishonest participants")
    if r["vr_cache"]["hits"] or any(o["by"] == "cache" for o in r["vr_obligations"]):
        bad.append("answers of an earlier run were used: compile with --no-smt-cache")
    if not r["vr_options"]["sol"] or r["vr_options"]["companionCheck"] != "require":
        bad.append("the options are weaker than those of --sol")
    if any(p["spr_status"] != "proven" for m in r["vr_solidity"] for p in m["smr_properties"]):
        bad.append("a companion contract is not proved")
    return bad


def gate_deployed(e):
    """Every app that is deployed, by this one or by one that it deploys."""
    r, bad = e["report"], []
    names = sorted(d["app"] for d in r["vr_deploys"])
    if names != sorted(e["acknowledged"]["deploys"]):
        bad.append("the apps that it deploys are not those in the manifest: " + (", ".join(names) or "none"))
    bad += deployed_apps(r, e["apps"], e["embedded"], e["unknownFiles"])
    for name, child in sorted(e["apps"].items()):
        ack = e["acknowledged"]["deploys"].get(name)
        bad += ["%s: %s" % (name, b) for b in cache_on(child["report"]) + integrity(child) + (unacknowledged(child["report"], ack) if ack else [])]
    return bad


def deployed_apps(r, apps, embedded, unknown):
    bad = ["no report is about " + f for f in unknown]
    for d in r["vr_deploys"]:
        name, child = d["app"], apps.get(d["app"])
        bad += ["%s: %s of %s is not proved" % (name, u["contract"], u["path"]) for u in d["unproven"]]
        if not child:
            bad.append(name + " is deployed, and has no report")
            continue
        c = child["report"]
        bad += ["%s: %s" % (name, b) for b in proved(c)]
        if c["vr_app"] != name or c["vr_deployedBy"] is None:
            bad.append(name + ": the report is about another app, or one that was compiled for itself")
        if {f["file"]: f["sha256"] for f in c["vr_outputs"]["files"]} != child["outputs"]:
            bad.append(name + ": the outputs in the report are not the files that are there")
        if c["vr_options"]["allowOversized"]:
            bad.append(name + ": it may be over the limits on the size of code")
        if (c["vr_compiler"], c["vr_solc"], c["vr_inputs"]) != (r["vr_compiler"], r["vr_solc"], r["vr_inputs"]):
            bad.append(name + ": compiled with something else, or from something else")
        if c["vr_outputs"]["creationCode"]["sha256"] not in [h for app, hs in embedded.items() if app != name for h in hs]:
            bad.append(name + ": no contract here deploys the bytecode of the report")
    return bad


def gate_integrity(e):
    r, bad = e["report"], []
    if {i["path"]: i["sha256"] for i in r["vr_inputs"]} != e["inputs"]:
        bad.append("the inputs in the report are not the files that were compiled")
    if {f["file"]: f["sha256"] for f in (r["vr_outputs"] or {"files": []})["files"]} != e["outputs"]:
        bad.append("the outputs in the report are not the files that are there")
    return bad + integrity(e)


def integrity(e):
    """Is the bytecode of a report what solc makes, and small enough?"""
    r, bad = e["report"], []
    if e["rebuilt"]["creationSha256"] != (r["vr_outputs"] or {}).get("creationCode", {}).get("sha256"):
        bad.append("solc gives other bytecode than the report has")
    if not e["rebuilt"]["sameAbi"]:
        bad.append("solc gives another ABI")
    if e["rebuilt"]["runtimeBytes"] > MAX_RUNTIME or e["rebuilt"]["creationBytes"] > MAX_INITCODE or r["vr_options"]["allowOversized"]:
        bad.append("it is over the limits on the size of code")
    return bad


def gate_reproducible(e):
    bad = ["another folder gives another " + f for f in e["differentFiles"]]
    if e["reproduceExit"] != 0:
        bad.append("reachc --reproduce ended with %s" % e["reproduceExit"])
    return bad


def gate_negative(e):
    bad = []
    for n in e["rejected"]:
        if n["outcome"] != "rejected" or n["emitted"]:
            bad.append(n["program"] + " is not refused, or something was emitted")
        if not n["expected"]:
            bad.append(n["program"] + ": the manifest does not say which claims must fail")
        missing = set(n["expected"]) - set(n["failed"])
        if missing:
            bad.append("%s: these claims no longer fail: %s" % (n["program"], ", ".join(sorted(missing))))
    return bad if e["rejected"] else ["there is no program with a mistake"]


def gate_integration(e):
    t = e["tests"]
    bad = [n for n, s in sorted(t.items()) if s != "Success"]
    return ["these tests did not pass: " + ", ".join(bad)] if bad else [] if t else ["no test ran"]


def gate_coverage(e):
    """Each property must rest on what the manifest says it rests on."""
    status = {}
    for o in e["report"]["vr_obligations"]:
        status.setdefault(o["message"], set()).add(o["status"])
    bad = []
    for p in e["properties"]:
        claims, tests = p.get("claims", []), p.get("tests", [])
        if not claims + tests or (p["classification"] == "PROVED" and not claims) or (p["classification"] != "PROVED" and not tests):
            bad.append("%s says %s without evidence of that kind" % (p["id"], p["classification"]))
        bad += ["%s: not proved: %s" % (p["id"], c) for c in claims if status.get(c) != {"proved"}]
        bad += ["%s: did not pass: %s" % (p["id"], t) for t in tests if e["tests"].get(t) != "Success"]
    return bad if e["properties"] else ["no property is stated"]


def gate_differential(e):
    d = e["differential"]
    if d["status"] != "agrees":
        return ["%s: %s" % (d["status"], d.get("detail", d.get("first")))]
    return [] if d["soliditySha256"] in e["outputs"].values() else ["another contract was compared"]


def gate_deployment(e):
    bad = []
    for fork, d in sorted(e["deployments"].items()):
        if d["status"] != "0x1":
            bad.append("the deployment failed on " + fork)
        elif not d["runtimeAsCompiled"]:
            bad.append("another contract was deployed on " + fork)
    return bad if e["deployments"] else ["it was not deployed"]


def gate_assumptions(e):
    return unacknowledged(e["report"], e["acknowledged"]) + ([] if e["assumptions"] else ["no assumption is stated"])


def unacknowledged(r, ack):
    """What the compiler reports as assumed must be in the manifest."""
    bad = []
    if r["vr_networkAssumptions"] and not ack["networkPayment"]:
        bad.append("not acknowledged: payments never exceed UInt.max")
    new = {a["ba_kind"] for a in r["vr_assumptions"]} - set(ack["other"])
    if new:
        bad.append("not acknowledged: " + ", ".join(sorted(new)))
    if sorted(str(s["sf_needs"]) for s in r["vr_stuckFunds"] or []) != sorted(ack["stuckFunds"]):
        bad.append("the warnings about stuck money are not those in the manifest")
    if sorted(m["smr_path"] for m in r["vr_solidity"]) != sorted(ack["companions"]):
        bad.append("the companion contracts are not those in the manifest")
    return bad


GATES = {
    "compilerVerification": gate_verification,
    "deployedApps": gate_deployed,
    "artifactIntegrity": gate_integrity,
    "reproducibleCompilation": gate_reproducible,
    "rejectedPrograms": gate_negative,
    "integrationTests": gate_integration,
    "invariantCoverage": gate_coverage,
    "differentialTests": gate_differential,
    "localDeployment": gate_deployment,
    "externalAssumptions": gate_assumptions,
}


def number(version):
    return [int(n) for n in re.findall(r"\d+", version)[:3]]


def reviews(e, manifest):
    """Those of this contract, as it is now, and of the compiler that made it."""
    commit = e.get("report", {}).get("vr_compiler", {}).get("commit")
    return [x for x in manifest["independentReviews"]
            if x["contract"] == e["name"] and commit and x["compilerCommit"] == commit and x["inputs"] == e.get("inputs")
            and all(x.get(k) for k in ("reviewer", "date", "report"))]


def assess(e, manifest):
    """The gates, and what follows from them."""
    gates = {}
    for name, gate in GATES.items():
        if name in e["notChecked"]:
            gates[name] = {"status": UNKNOWN, "reasons": [e["notChecked"][name]]}
            continue
        try:
            bad = gate(e)
        except (KeyError, TypeError, ValueError) as x:
            gates[name] = {"status": UNKNOWN, "reasons": ["the evidence cannot be read: %r" % x]}
            continue
        gates[name] = {"status": FAIL if bad else PASS, "reasons": bad}
    # Whatever is not known to be small blocks, also a severity with a typo.
    critical = [f["id"] for f in manifest["openFindings"] if f.get("severity") not in ("medium", "low")]
    gates["openFindings"] = {"status": FAIL if critical else PASS, "reasons": critical}
    compiler = e.get("report", {}).get("vr_compiler", {"version": "0", "commit": None})
    why = []
    if not compiler["commit"]:
        why.append("the compiler does not know its commit, so it is not a release")
    if number(compiler["version"]) <= number(manifest["compilerAfter"]):
        why.append("no version after %s: %s" % (manifest["compilerAfter"], manifest["compilerAfterWhy"]))
    alone = [] if reviews(e, manifest) else ["nobody independent has reviewed this commit of the compiler and this source"]
    states = {g["status"] for g in gates.values()}
    result = "BLOCKED" if FAIL in states else "RESEARCH_ONLY" if UNKNOWN in states else "TESTNET_READY" if why or alone else "MAINNET_CANDIDATE"
    gates["releasedCompiler"] = {"status": FAIL if why else PASS, "reasons": why}
    gates["independentReview"] = {"status": FAIL if alone else PASS, "reasons": alone}
    return gates, result


# Collecting the evidence

class NotChecked(Exception):
    pass


ERRORS = (NotChecked, emitted_bytecode.Mismatch, OSError, ValueError, KeyError, subprocess.SubprocessError)


def compile_in(folder, program):
    """In a copy of the program's folder, so that nothing is left from before."""
    d, name = os.path.join(folder, "program"), os.path.basename(program)
    os.makedirs(d)
    for f in glob.glob(os.path.join(ROOT, os.path.dirname(program), "*.verum")):
        shutil.copy(f, d)
    out = os.path.join(d, "out")
    r = run([REACHC, "--disable-reporting", "--sol", "--no-smt-cache", "--diagnostics", os.path.join(folder, "diagnostics.json"),
             "-o", out, name], cwd=d)
    return d, out, r


def digests(folder):
    return {f: emitted_bytecode.digest(emitted_bytecode.read(os.path.join(folder, f))) for f in sorted(os.listdir(folder))}


def collect_apps(folder, base):
    """What is in the folder beside the files of the app BASE: those of the apps
    that it deploys, and the digest of all bytecode that a contract contains."""
    report = read_json(os.path.join(folder, base + ".verify.json"))
    there, apps, embedded = digests(folder), {}, {}
    prefix = base[:-len(report["vr_app"])]

    def take(app):
        own = {f: there.pop(f) for f in list(there) if f.startswith(prefix + app + ".")}
        own.pop(prefix + app + ".verify.json", None)
        sol = os.path.join(folder, prefix + app + ".sol")
        if os.path.exists(sol):
            code = re.findall(r'hex"((?:[0-9a-f]{2})+)"', emitted_bytecode.read(sol).decode())
            embedded[app] = sorted({emitted_bytecode.digest(bytes.fromhex(h)) for h in code})
        return own

    outputs = take(report["vr_app"])
    for app in [d["app"] for d in report["vr_deploys"]]:
        path = os.path.join(folder, prefix + app + ".verify.json")
        if os.path.exists(path):
            apps[app] = {"report": read_json(path), "reportSha256": there[prefix + app + ".verify.json"], "outputs": take(app)}
    return outputs, apps, embedded, sorted(there)


def rebuild(sol, report):
    """What solc makes of an emitted file, with the settings of its report."""
    built = emitted_bytecode.compile_with(emitted_bytecode.read(sol).decode(), json.dumps(report["vr_solc"]["settings"], sort_keys=True))
    creation, runtime = bytes.fromhex(built["evm"]["bytecode"]["object"]), built["evm"]["deployedBytecode"]
    return {
        "creationSha256": emitted_bytecode.digest(creation), "creationBytes": len(creation),
        "runtimeSha256": emitted_bytecode.digest(bytes.fromhex(runtime["object"])), "runtimeBytes": len(runtime["object"]) // 2,
        "sameAbi": built["abi"] == read_json(sol[:-len(".sol")] + ".abi.json"),
    }, creation, runtime


def collect_compile(c, e, tmp):
    d, out, r = compile_in(os.path.join(tmp, "one"), c["program"])
    base = os.path.basename(c["program"])[:-len(".verum")] + ".main"
    report = os.path.join(out, base + ".verify.json")
    if not os.path.exists(report):
        raise NotChecked("reachc wrote no report: " + (r.stdout + r.stderr)[-500:])
    e["report"] = read_json(report)
    if r.returncode != 0:
        raise NotChecked("reachc refused it")
    e["reportSha256"] = emitted_bytecode.digest(emitted_bytecode.read(report))
    e["outputs"], e["apps"], e["embedded"], e["unknownFiles"] = collect_apps(out, base)
    e["inputs"] = {i["path"]: emitted_bytecode.digest(emitted_bytecode.read(os.path.join(d, i["path"]))) for i in e["report"]["vr_inputs"]}
    # Another folder, at another depth
    _, out2, _ = compile_in(os.path.join(tmp, "two", "deeper"), c["program"])
    one, two = digests(out), digests(out2)
    e["differentFiles"] = sorted(f for f in set(one) | set(two) if one.get(f) != two.get(f))
    e["reproduceExit"] = run([REACHC, "--reproduce", os.path.relpath(report, d)], cwd=d).returncode
    sol = os.path.join(out, base + ".sol")
    e["rebuilt"], creation, runtime = rebuild(sol, e["report"])
    for app, child in e["apps"].items():
        child["rebuilt"], _, _ = rebuild(os.path.join(out, base[:-len(e["report"]["vr_app"])] + app + ".sol"), child["report"])
    if runtime.get("immutableReferences"):
        raise NotChecked("it has immutables, so its runtime code depends on the deployment")
    return sol, creation, "0x" + runtime["object"]


def collect_rejected(c, tmp):
    found = []
    for i, n in enumerate(c["rejected"]):
        folder = os.path.join(tmp, "rejected%d" % i)
        _, out, _ = compile_in(folder, n["program"])
        ds = read_json(os.path.join(folder, "diagnostics.json"))
        found.append({
            "program": n["program"], "outcome": ds["outcome"], "expected": n["claims"],
            # Undecided is not a refusal for the right reason.
            "failed": sorted({x["label"] for x in ds["diagnostics"] if x["status"] == "failed" and x["label"]}),
            "emitted": [f for f in os.listdir(out) if not f.endswith(".verify.json")] if os.path.isdir(out) else [],
        })
    return found


def collect_tests(c, sol, tmp):
    """The tests on the bytecode whose digest is in the report, and gas."""
    w, i = os.path.join(tmp, "foundry"), c["integration"]
    os.makedirs(os.path.join(w, "src"))
    if i["kind"] == "playground":
        name = i["level"]
        shutil.copytree(PLAY, os.path.join(w, "test"))
    else:
        name = "index.main"
        shutil.copytree(os.path.join(ROOT, os.path.dirname(c["program"]), "foundry-test"), os.path.join(w, "test"),
                        ignore=lambda _, fs: [f for f in fs if not f.endswith(".sol")])
    with open(os.path.join(w, "foundry.toml"), "w") as f:
        f.write(TOML)
    emitted_bytecode.put_all(w, {name: sol})
    r = run(["forge", "test", "--json", "--match-contract", i["contracts"]], cwd=w)
    try:
        suites = json.loads(r.stdout[r.stdout.index("{"):])
    except ValueError:
        raise NotChecked("forge test: " + (r.stdout + r.stderr)[-800:])
    tests = {"%s::%s" % (s.split(":")[-1], t.split("(")[0]): v["status"] for s, x in suites.items() for t, v in x["test_results"].items()}
    g = run(["forge", "test", "--isolate", "-vvvv", "--match-contract", i["benchmark"], "--match-test", "test_benchmark"], cwd=w)
    gas = [int(n) for n in re.findall(r"emit Step\(.*?(?:generated|gas): (\d+)", g.stdout)]
    return tests, gas


def collect_differential(c, sol, tmp):
    spec = importlib.util.spec_from_file_location("verum_differential", os.path.join(ROOT, "scripts", "verum-differential.py"))
    d = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(d)
    options = argparse.Namespace(seed=1, sequences=100, calls=16, jobs=1)
    out = os.path.join(tmp, "differential")
    os.makedirs(out)
    p = d.Program(c["name"], os.path.join(ROOT, c["program"]), out)
    # From the same working folder as above, so that it is the same Solidity.
    r = d.check([p], options, out, {})[c["name"]]
    return dict(r, seed=1)


def rpc(port, method, *params):
    body = json.dumps({"jsonrpc": "2.0", "id": 1, "method": method, "params": list(params)}).encode()
    q = urllib.request.Request("http://127.0.0.1:%d" % port, body, {"Content-Type": "application/json"})
    with urllib.request.urlopen(q, timeout=20) as f:
        a = json.load(f)
    if "error" in a:
        raise NotChecked("%s: %s" % (method, a["error"]))
    return a["result"]


def collect_deployment(c, creation, runtime, abi, fork):
    """On a chain of its own, with one of Anvil's public accounts."""
    inputs = [i for x in abi if x["type"] == "constructor" for i in x["inputs"]]
    words = [t["type"] for i in inputs for t in i.get("components", [i])]
    if len(words) != len(c["constructor"]) or not set(words) <= {"uint256", "address"}:
        raise NotChecked("the manifest does not have the constructor's arguments")
    data = creation + b"".join(int(w, 0).to_bytes(32, "big") for w in c["constructor"])
    with socket.socket() as s:
        s.bind(("127.0.0.1", 0))
        port = s.getsockname()[1]
    chain = subprocess.Popen(["anvil", "--port", str(port), "--hardfork", fork, "--silent"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    try:
        for _ in range(100):
            try:
                who = rpc(port, "eth_accounts")[0]
                break
            except OSError:
                if chain.poll() is not None:
                    raise NotChecked("anvil does not start for " + fork)
                time.sleep(0.1)
        else:
            raise NotChecked("anvil does not answer")
        tx = rpc(port, "eth_sendTransaction", {"from": who, "data": "0x" + data.hex(), "value": hex(int(c["value"])), "gas": hex(10 ** 7)})
        for _ in range(100):
            got = rpc(port, "eth_getTransactionReceipt", tx)
            if got:
                break
            time.sleep(0.1)
        else:
            raise NotChecked("no receipt")
        there = rpc(port, "eth_getCode", got["contractAddress"], "latest") if got["status"] == "0x1" else None
        return {"status": got["status"], "gasUsed": int(got["gasUsed"], 16), "runtimeAsCompiled": there == runtime}
    finally:
        chain.terminate()
        chain.wait()


def collect(c, manifest, tmp):
    e = {"name": c["name"], "notChecked": {}, "properties": c["properties"], "acknowledged": c["acknowledged"], "assumptions": c["assumptions"]}

    def attempt(gates, f, *args):
        try:
            return f(*args)
        except ERRORS as x:
            for g in gates:
                e["notChecked"][g] = str(x)[-900:] or repr(x)

    with concurrent.futures.ThreadPoolExecutor(6) as pool:
        rejected = pool.submit(attempt, ["rejectedPrograms"], collect_rejected, c, tmp)
        built = attempt(["artifactIntegrity", "deployedApps", "reproducibleCompilation", "integrationTests", "differentialTests", "localDeployment"],
                        collect_compile, c, e, tmp)
        if built:
            sol, creation, runtime = built
            tests = pool.submit(attempt, ["integrationTests"], collect_tests, c, sol, tmp)
            same = pool.submit(attempt, ["differentialTests"], collect_differential, c, sol, tmp)
            abi = read_json(sol[:-len(".sol")] + ".abi.json")
            forks = {f: pool.submit(attempt, ["localDeployment"], collect_deployment, c, creation, runtime, abi, f) for f in manifest["hardforks"]}
            e["tests"], e["gasOfCalls"] = tests.result() or ({}, [])
            e["differential"] = same.result()
            e["deployments"] = {f: r.result() for f, r in forks.items() if r.result()}
        e["rejected"] = rejected.result()
    return e


def environment():
    def first(cmd):
        try:
            r = run(cmd)
            return (r.stdout + r.stderr).strip()
        except OSError:
            return ""
    git = ["git", "-C", ROOT]
    return {
        "commit": first(git + ["rev-parse", "HEAD"]), "changedFiles": bool(first(git + ["status", "--porcelain"])),
        "system": platform.system(), "systemVersion": platform.release(), "machine": platform.machine(),
        "reachc": first([REACHC, "--version"]).split("\n")[0], "z3": first(["z3", "--version"]),
        "solc": first(["solc", "--version"]).split("\n")[-1], "forge": first(["forge", "--version"]).split("\n")[0],
    }


def summary(c, e, gates, result):
    """What goes into readiness.json: enough to compare, and not the claims."""
    r = e.get("report")
    x = {"title": c["title"], "program": c["program"], "result": result, "gates": gates, "properties": c["properties"], "assumptions": c["assumptions"],
         "tests": e.get("tests"), "rejected": e.get("rejected"), "gasOfCalls": e.get("gasOfCalls"), "deployments": e.get("deployments"),
         "independentReviews": e["reviews"], "code": e.get("rebuilt"), "reportSha256": e.get("reportSha256"), "inputs": e.get("inputs"), "outputs": e.get("outputs")}
    if r:
        x["report"] = {k: r[k] for k in ("vr_verified", "vr_theoremCount", "vr_succeeded", "vr_failed", "vr_timedOut", "vr_queries", "vr_compiler",
                                         "vr_solver", "vr_solc", "vr_assumptions", "vr_networkAssumptions", "vr_stuckFunds", "vr_deploys")}
        x["companions"] = companions(r)
        by = {}
        for o in r["vr_obligations"]:
            by[o["by"]] = by.get(o["by"], 0) + o["count"]
        x["claimsSettledBy"] = by
    if e.get("differential"):
        x["differential"] = {k: v for k, v in e["differential"].items() if k in ("status", "detail", "seed", "sequences", "calls", "rejectedBecause", "functions", "transfers")}
    return x


def companions(r):
    return [{"path": m["smr_path"], "contract": m["smr_contract"], "copy": m["smr_artifact"],
             "sha256": next((f["sha256"] for f in r["vr_outputs"]["files"] if f["file"] == m["smr_artifact"]), None),
             "proven": sum(p["spr_status"] == "proven" for p in m["smr_properties"]), "properties": len(m["smr_properties"])}
            for m in r["vr_solidity"]]


def evidence(path):
    """What a reviewer can learn from a folder that reachc wrote."""
    folder, base = os.path.dirname(os.path.abspath(path)), os.path.basename(path)[:-len(".verify.json")]
    r = read_json(path)
    outputs, apps, embedded, unknown = collect_apps(folder, base)
    bad = proved(r)
    if {f["file"]: f["sha256"] for f in r["vr_outputs"]["files"]} != outputs:
        bad.append("the outputs in the report are not the files that are there")
    bad += deployed_apps(r, apps, embedded, unknown)
    everything = {r["vr_app"]: r, **{n: a["report"] for n, a in apps.items()}}
    creation = {x["vr_outputs"]["creationCode"]["sha256"]: n for n, x in everything.items()}
    for name, x in everything.items():
        sol = os.path.join(folder, base[:-len(r["vr_app"])] + name + ".sol")
        print("%s: %s, %d claims, by reachc %s (%s)" % (name, "verified" if x["vr_verified"] else "NOT VERIFIED", x["vr_theoremCount"],
                                                       x["vr_compiler"]["version"], x["vr_compiler"]["commit"] or "not a release"))
        print("  creation code %s" % x["vr_outputs"]["creationCode"]["sha256"])
        print("  itself deploys: %s" % (", ".join(sorted(creation[h] for h in embedded.get(name, []) if h in creation)) or "no app"))
        if cache_on(x):
            print("  the solver's cache was on: %d answers came from it" % x["vr_cache"]["hits"])
        for c in companions(x):
            print("  companion %(contract)s of %(path)s: %(proven)d of %(properties)d properties proven; %(copy)s, %(sha256)s" % c)
        for a in x["vr_assumptions"]:
            print("  assumed at %(ba_at)s: %(ba_callee)s, %(ba_assumed)s" % a)
        try:
            emitted_bytecode.emitted(sol)
        except (emitted_bytecode.Mismatch, OSError, subprocess.SubprocessError) as m:
            bad.append("%s: %s" % (name, m))
    for b in bad:
        print("WRONG " + b)
    if not bad:
        print("the reports, the Solidity and the bytecode belong together")
    return 1 if bad else 0


def deploys_example(tmp):
    """Does --evidence follow a real app that deploys one that deploys another,
    and notice when a file of the last one is another?"""
    d = os.path.join(tmp, "deploys")
    shutil.copytree(os.path.join(ROOT, "research", "verum", "mainnet", "deploys"), d, ignore=shutil.ignore_patterns("build"))
    script, report = [sys.executable, os.path.abspath(__file__), "--evidence"], os.path.join(d, "out", "index.main.verify.json")
    default = os.path.join(d, "default", "index.main.verify.json")
    # With an empty cache of its own, so that no answer can come from it.
    for flags in (["--no-smt-cache", "-o", "out"], ["--dir-dot-reach", os.path.join(d, ".reach"), "-o", "default"]):
        r = run([REACHC, "--disable-reporting", "--sol"] + flags + ["index.rsh"], cwd=d)
        if r.returncode != 0:
            raise NotChecked("reachc does not compile the app that deploys others: " + (r.stdout + r.stderr)[-500:])
    usual = run(script + [default])
    if usual.returncode != 0 or "cache was on: 0 answers" not in usual.stdout:
        return "what reachc writes without options is not accepted: " + (usual.stdout + usual.stderr)[-900:]
    changed = read_json(default)
    changed["vr_cache"]["hits"] = 1
    with open(default, "w") as f:
        json.dump(changed, f)
    if run(script + [default]).returncode != 1:
        return "an answer of an earlier run is not noticed"
    good = run(script + [report])
    chain = re.findall(r"itself deploys: (.*)", good.stdout)
    if good.returncode != 0 or chain != ["Kid", "Baby", "no app"]:
        return "an app that deploys others is not followed: " + (good.stdout + good.stderr)[-900:]
    with open(os.path.join(d, "out", "index.Baby.sol"), "a") as f:
        f.write("\n")
    if run(script + [report]).returncode != 1:
        return "a changed file of a deployed app is not noticed"
    os.remove(os.path.join(d, "out", "index.Baby.verify.json"))
    if "Baby is deployed, and has no report" not in run(script + [report]).stdout:
        return "a missing report of a deployed app is not noticed"
    return None


def check_deploys(tmp):
    """What is wrong with --evidence, and why that could not be checked."""
    try:
        return deploys_example(tmp), None
    except ERRORS as x:
        return None, str(x)[-900:] or repr(x)


def self_test(manifest):
    """Does each gate notice what it is for? Uses no tools."""
    claim = {"message": "m", "status": "proved", "by": "solver", "count": 2}
    good = {
        "name": "a", "notChecked": {}, "apps": {}, "embedded": {"main": []}, "unknownFiles": [],
        "report": {"vr_verified": True, "vr_verifyArithmetic": True, "vr_theoremCount": 2, "vr_succeeded": 2, "vr_failed": 0, "vr_timedOut": 0,
                   "vr_failures": [], "vr_obligations": [claim], "vr_modes": [1, 2], "vr_cache": {"enabled": False, "hits": 0}, "vr_solidity": [],
                   "vr_options": {"sol": True, "companionCheck": "require", "allowOversized": False}, "vr_inputs": [{"path": "p", "sha256": "1"}],
                   "vr_outputs": {"files": [{"file": "f", "sha256": "2"}], "creationCode": {"sha256": "3"}},
                   "vr_assumptions": [], "vr_networkAssumptions": [], "vr_stuckFunds": [], "vr_deploys": [], "vr_app": "main", "vr_deployedBy": None, "vr_solc": {},
                   "vr_compiler": {"version": "999.0.0", "commit": "c"}},
        "inputs": {"p": "1"}, "outputs": {"f": "2"}, "differentFiles": [], "reproduceExit": 0,
        "rebuilt": {"creationSha256": "3", "sameAbi": True, "runtimeBytes": 1, "creationBytes": 1},
        "rejected": [{"program": "n", "outcome": "rejected", "emitted": [], "expected": ["x"], "failed": ["x"]}],
        "tests": {"T::t": "Success"}, "differential": {"status": "agrees", "soliditySha256": "2"},
        "properties": [{"id": "1", "classification": "PROVED", "claims": ["m"]}, {"id": "2", "classification": "INTEGRATION_TESTED", "tests": ["T::t"]}],
        "deployments": {"paris": {"status": "0x1", "runtimeAsCompiled": True}},
        "acknowledged": {"networkPayment": False, "companions": [], "other": [], "stuckFunds": [], "deploys": {}}, "assumptions": ["a"],
    }
    review = {"contract": "a", "reviewer": "r", "date": "d", "report": "u", "compilerCommit": "c", "inputs": {"p": "1"}}
    empty = dict(manifest, openFindings=[], independentReviews=[review])
    kid = {"report": dict(good["report"], vr_app="Kid", vr_deployedBy="main", vr_outputs={"files": [{"file": "k", "sha256": "5"}], "creationCode": {"sha256": "6"}}),
           "outputs": {"k": "5"}, "rebuilt": {"creationSha256": "6", "sameAbi": True, "runtimeBytes": 1, "creationBytes": 1}}
    nothing = {"networkPayment": False, "companions": [], "other": [], "stuckFunds": []}

    def deploys(*changes):
        """It deploys an app, as the manifest says, and then something is wrong."""
        def f(e):
            e["report"]["vr_deploys"] = [{"app": "Kid", "unproven": []}]
            e["acknowledged"]["deploys"], e["apps"], e["embedded"] = {"Kid": nothing}, {"Kid": copy.deepcopy(kid)}, {"main": ["6"], "Kid": []}
            for change in changes:
                change(e)
        return f

    def at(path, value):
        def f(e):
            for k in path[:-1]:
                e = e[k]
            e[path[-1]] = value
        return f

    cases = [("nothing is wrong", lambda e: None, None, "MAINNET_CANDIDATE"), ("nor with an app that it deploys", deploys(), None, "MAINNET_CANDIDATE")] + [
        (what, change, gate, "BLOCKED") for what, change, gate in [
            ("a claim is undecided", at(["report", "vr_obligations", 0, "status"], "undecided"), "compilerVerification"),
            ("a claim timed out", at(["report", "vr_timedOut"], 1), "compilerVerification"),
            ("it is not verified", at(["report", "vr_verified"], False), "compilerVerification"),
            ("a claim is missing", at(["report", "vr_theoremCount"], 3), "compilerVerification"),
            ("the cache was on", at(["report", "vr_cache", "enabled"], True), "compilerVerification"),
            ("an answer came from the cache", at(["report", "vr_cache", "hits"], 1), "compilerVerification"),
            ("the cache was on for a deployed app", deploys(at(["apps", "Kid", "report", "vr_cache"], {"enabled": True, "hits": 0})), "deployedApps"),
            ("companions were not checked", at(["report", "vr_options", "companionCheck"], "warn"), "compilerVerification"),
            ("an app is deployed that the manifest does not have", deploys(at(["acknowledged", "deploys"], {})), "deployedApps"),
            ("a deployed app has no report", deploys(at(["apps"], {})), "deployedApps"),
            ("a deployed app is not verified", deploys(at(["apps", "Kid", "report", "vr_verified"], False)), "deployedApps"),
            ("a companion of a deployed app is not proved", deploys(at(["report", "vr_deploys", 0, "unproven"], [{"path": "V", "contract": "V"}])), "deployedApps"),
            ("the Solidity of a deployed app is another", deploys(at(["apps", "Kid", "outputs", "k"], "9")), "deployedApps"),
            ("other bytecode is deployed", deploys(at(["embedded", "main"], ["9"])), "deployedApps"),
            ("a deployed app is from another compile", deploys(at(["apps", "Kid", "report", "vr_inputs"], [])), "deployedApps"),
            ("a deployed app assumes something", deploys(at(["apps", "Kid", "report", "vr_assumptions"], [{"ba_kind": "remote"}])), "deployedApps"),
            ("a deployed app can leave money stuck", deploys(at(["apps", "Kid", "report", "vr_stuckFunds"], [{"sf_needs": "A"}])), "deployedApps"),
            ("a deployed app has another companion", deploys(at(["apps", "Kid", "report", "vr_solidity"], [{"smr_path": "V", "smr_properties": []}])), "deployedApps"),
            ("a deployed app may be too large", deploys(at(["apps", "Kid", "report", "vr_options"], dict(good["report"]["vr_options"], allowOversized=True))), "deployedApps"),
            ("solc makes another deployed app", deploys(at(["apps", "Kid", "rebuilt", "creationSha256"], "9")), "deployedApps"),
            ("a program with a mistake may fail for any reason", at(["rejected", 0, "expected"], []), "rejectedPrograms"),
            ("a file is there that no report is about", at(["unknownFiles"], ["x"]), "deployedApps"),
            ("the source is another", at(["inputs", "p"], "9"), "artifactIntegrity"),
            ("the Solidity is another", at(["outputs", "f"], "9"), "artifactIntegrity"),
            ("the bytecode is another", at(["rebuilt", "creationSha256"], "9"), "artifactIntegrity"),
            ("the ABI is another", at(["rebuilt", "sameAbi"], False), "artifactIntegrity"),
            ("it is too large", at(["rebuilt", "runtimeBytes"], MAX_RUNTIME + 1), "artifactIntegrity"),
            ("a second compile differs", at(["differentFiles"], ["f"]), "reproducibleCompilation"),
            ("it cannot be reproduced", at(["reproduceExit"], 1), "reproducibleCompilation"),
            ("a mistake is accepted", at(["rejected", 0, "outcome"], "success"), "rejectedPrograms"),
            ("a mistake is refused for another reason", at(["rejected", 0, "failed"], ["y"]), "rejectedPrograms"),
            ("a test fails", at(["tests", "T::u"], "Failure"), "integrationTests"),
            ("no test ran", at(["tests"], {}), "integrationTests"),
            ("a property has no claim", at(["properties", 0, "claims"], ["other"]), "invariantCoverage"),
            ("a tested property is said to be proved", at(["properties", 1, "classification"], "PROVED"), "invariantCoverage"),
            ("the interpreter disagrees", at(["differential", "status"], "disagreement"), "differentialTests"),
            ("another contract was compared", at(["differential", "soliditySha256"], "9"), "differentialTests"),
            ("other code was deployed", at(["deployments", "paris", "runtimeAsCompiled"], False), "localDeployment"),
            ("the deployment fails", at(["deployments", "paris", "status"], "0x0"), "localDeployment"),
            ("a new assumption", at(["report", "vr_assumptions"], [{"ba_kind": "remote"}]), "externalAssumptions"),
            ("a new warning about stuck money", at(["report", "vr_stuckFunds"], [{"sf_needs": "A"}]), "externalAssumptions")]
    ] + [
        ("something was not checked", at(["notChecked", "localDeployment"], "no anvil"), "localDeployment", "RESEARCH_ONLY"),
        ("evidence is missing", lambda e: e.pop("tests"), "integrationTests", "RESEARCH_ONLY"),
        ("the compiler is not a release", at(["report", "vr_compiler", "commit"], None), "releasedCompiler", "TESTNET_READY"),
        ("the review is of another contract", at(["name"], "b"), "independentReview", "TESTNET_READY"),
        ("the review is of another compiler", at(["report", "vr_compiler", "commit"], "d"), "independentReview", "TESTNET_READY"),
        ("an older report does not say what is deployed", lambda e: e["report"].pop("vr_deploys"), "deployedApps", "RESEARCH_ONLY"),
        ("the release is too old", at(["report", "vr_compiler", "version"], manifest["compilerAfter"]), "releasedCompiler", "TESTNET_READY"),
    ]
    wrong = 0
    for what, change, gate, want in cases:
        e = copy.deepcopy(good)
        change(e)
        gates, result = assess(e, empty)
        ok = result == want and (gate is None or gates[gate]["status"] != PASS)
        wrong += not ok
        print("%s %s: %s" % ("ok  " if ok else "FAIL", what, result))
    for what, change in (("nobody has reviewed it", []), ("the review is of another source", [dict(review, inputs={"p": "2"})]),
                         ("the review does not say who did it", [dict(review, reviewer="")])):
        gates, result = assess(good, dict(empty, independentReviews=change))
        ok = result == "TESTNET_READY" and gates["independentReview"]["status"] == FAIL
        wrong += not ok
        print("%s %s: %s" % ("ok  " if ok else "FAIL", what, result))
    for severity, want in (("critical", "BLOCKED"), ("high", "BLOCKED"), ("Critical", "BLOCKED"), (None, "BLOCKED"), ("medium", "MAINNET_CANDIDATE")):
        _, result = assess(good, dict(empty, openFindings=[{"id": "F", "severity": severity}]))
        wrong += result != want
        print("%s a finding is open whose severity is %s: %s" % ("ok  " if result == want else "FAIL", severity, result))
    global REACHC
    old, REACHC = REACHC, os.path.join(ROOT, "no-such-reachc")
    with tempfile.TemporaryDirectory() as tmp:
        broken, unchecked = check_deploys(tmp)
    REACHC = old
    ok = broken is None and unchecked is not None
    wrong += not ok
    print("%s there is no reachc: %s" % ("ok  " if ok else "FAIL", unchecked))
    return 1 if wrong else 0


def main(args):
    if args == ["--self-test"]:
        return self_test(read_json(MANIFEST))
    if len(args) == 2 and args[0] == "--evidence" and args[1].endswith(".verify.json"):
        return evidence(args[1])
    if len(args) > 1 or any(a.startswith("-") for a in args):
        print(__doc__)
        return 2
    manifest = read_json(MANIFEST)
    os.environ["REACHC"], os.environ["INTERP"] = REACHC, INTERP
    with tempfile.TemporaryDirectory() as tmp:
        out = os.path.abspath(args[0]) if args else tmp
        os.makedirs(out, exist_ok=True)
        with concurrent.futures.ThreadPoolExecutor(3) as pool:
            jobs = [(c, pool.submit(collect, c, manifest, os.path.join(tmp, c["name"]))) for c in manifest["contracts"]]
            wrong, unchecked = pool.submit(check_deploys, tmp).result()
            found = [(c, j.result()) for c, j in jobs]
        contracts = {}
        for c, e in found:
            gates, result = assess(e, manifest)
            e["reviews"] = reviews(e, manifest)
            contracts[c["name"]] = summary(c, e, gates, result)
            print("%s: %s" % (c["name"], result))
            for name, g in gates.items():
                print("  %-8s%s%s" % (g["status"], name, "".join("\n            " + r for r in g["reasons"])))
        worst = min((x["result"] for x in contracts.values()), key=RESULTS.index)
        with open(os.path.join(out, "readiness.json"), "w") as f:
            json.dump({"format": "verum-readiness/2", "notice": NOTICE, "result": worst, "independentReviews": manifest["independentReviews"],
                       "openFindings": manifest["openFindings"], "environment": environment(), "contracts": contracts}, f, indent=1, sort_keys=True, ensure_ascii=False)
            f.write("\n")
    print("result: " + worst)
    if wrong:
        print("the check of deployed apps does not work: " + wrong)
        return 1
    if unchecked:
        print("the check of deployed apps could not be made: " + unchecked)
    return {"BLOCKED": 1, "RESEARCH_ONLY": 3}.get(worst, 3 if unchecked else 0)


REACHC = shutil.which(os.environ.get("REACHC", "reachc")) or "reachc"
INTERP = shutil.which(os.environ.get("INTERP", "verum-interp")) or "verum-interp"
if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
