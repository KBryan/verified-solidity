#!/usr/bin/env python3
"""check-verum-solidity-tools: what Solidity's own tools say about the mistakes
that Verum rejects.

usage: scripts/check-verum-solidity-tools.py [--accept] [--no-forge]

Each directory of research/verum/evidence/solidity-tools/contracts has a
contract with one mistake (Bad.sol) and its corrected twin (Good.sol). Each is
given to:

  solc            does it compile?
  slither         its default detectors
  smt-default     SMTChecker (CHC engine), default targets
  smt-all         SMTChecker, all targets, so overflow and underflow too
  smt-property    SMTChecker on assertions only, with the `//@` lines of the
                  contract switched on, which state the property that the
                  mistake breaks

SMTChecker gets 5 seconds for each query, or 20 with a property. With its
default limit it proves less, and so reports more about correct contracts.

A tool catches a mistake if it reports something about Bad.sol, as a pair of a
check and a function, that it does not report about Good.sol. The results must
be those in results.json; --accept rewrites it. Then test/Mistakes.t.sol checks
with forge that each mistake is real.

Needs solc and slither (or SLITHER=path) at the versions below, and forge.
JOBS is how many tools run at once (default 4).
"""

import concurrent.futures
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
HERE = os.path.join(ROOT, "research", "verum", "evidence", "solidity-tools")
CONTRACTS = os.path.join(HERE, "contracts")
RESULTS = os.path.join(HERE, "results.json")
SLITHER = os.environ.get("SLITHER", "slither")
SOLC = "0.8.26"
SLITHER_VERSION = "0.11.6"
TIMEOUT = 300
TARGETS = {"smt-default": "default", "smt-all": "all", "smt-property": "assert"}
TOOLS = ("solc", "slither", "smt-default", "smt-all", "smt-property")

SMT = re.compile(r"^(Warning|Info): (?:CHC|BMC): (.*)$")
AT = re.compile(r"^\s*--> .*?:(\d+):\d+:")


def run(cmd, cwd):
    return subprocess.run(cmd, cwd=cwd, capture_output=True, text=True, timeout=TIMEOUT)


def function_at(src, line):
    """The function around a line, or `contract`."""
    name = "contract"
    for text in src.split("\n")[:line]:
        m = re.match(r"    (?:function (\w+)|(constructor))\b", text)
        if m:
            name = m.group(1) or m.group(2)
        elif text == "}" or re.match(r"contract ", text):
            name = "contract"
    return name


def smt(path, cwd, src, targets):
    limit = ["--model-checker-timeout", "20000" if targets == "assert" else "5000"]
    r = run(["solc", "--model-checker-engine", "chc", "--model-checker-solvers", "z3",
             "--model-checker-targets", targets, "--model-checker-show-unproved",
             "--model-checker-show-proved-safe"] + limit + [path], cwd)
    if r.returncode != 0:
        return None
    out, lines = [], r.stderr.split("\n")
    for i, text in enumerate(lines):
        m = SMT.match(text)
        if not m:
            if re.match(r"(Warning|Error): .*(solver|analysis was not possible|SMTChecker)", text):
                raise RuntimeError("%s: %s" % (path, text))
            continue
        said = m.group(2)
        status = "proved" if "is safe" in said else "refuted" if "happens here" in said else "unproved"
        check = re.split(r" \(| check is safe| happens here| might happen", said)[0].lower()
        # A counterexample can come between the message and its location.
        at = None
        for x in lines[i + 1:]:
            at = AT.match(x)
            if at or re.match(r"(Warning|Info|Error): ", x):
                break
        if at is None:
            raise RuntimeError("%s: no location for: %s" % (path, text))
        out.append({"check": check, "function": function_at(src, int(at.group(1))), "status": status})
    return out


def slither(path, cwd, src):
    r = run([SLITHER, path, "--json", "-", "--solc", shutil.which("solc")], cwd)
    d = json.loads(r.stdout)
    if not d["success"]:
        return None
    out = []
    for x in d["results"].get("detectors", []):
        # The first element is what the finding is about.
        e = x["elements"][0] if x["elements"] else None
        line = min(e["source_mapping"]["lines"]) if e and e["source_mapping"]["lines"] else 1
        out.append({"check": x["check"], "function": function_at(src, line), "status": x["impact"].lower()})
    return out


def job(level, which, tool):
    with open(os.path.join(CONTRACTS, level, which + ".sol")) as f:
        src = f.read()
    if tool == "smt-property":
        if "//@ " not in src:
            return "no property"
        src = src.replace("//@ ", "")
    with tempfile.TemporaryDirectory() as t:
        name = which + ".sol"
        with open(os.path.join(t, name), "w") as f:
            f.write(src)
        if run(["solc", "--bin", name], t).returncode != 0:
            return "does not compile"
        if tool == "solc":
            return []
        found = slither(name, t, src) if tool == "slither" else smt(name, t, src, TARGETS[tool])
        if found is None:
            raise RuntimeError("%s failed on %s/%s" % (tool, level, which))
        return sorted(found, key=lambda x: (x["function"], x["check"], x["status"]))


def reports(found):
    return [x for x in found if x["status"] != "proved"] if isinstance(found, list) else []


def caught(bad, good):
    if bad == "does not compile":
        return "refused"
    if isinstance(bad, str):
        return bad
    key = lambda x: (x["check"], x["function"])
    known = {key(x) for x in reports(good)}
    new = [x for x in reports(bad) if key(x) not in known]
    if not new:
        return "missed"
    return "; ".join(sorted({"%s in %s (%s)" % (x["check"], x["function"], x["status"]) for x in new}))


def analyse():
    levels = sorted(os.listdir(CONTRACTS))
    raw = {}
    with concurrent.futures.ThreadPoolExecutor(int(os.environ.get("JOBS", "4"))) as pool:
        todo = {pool.submit(job, l, w, t): (l, w, t) for l in levels for w in ("Bad", "Good") for t in TOOLS}
        for f in concurrent.futures.as_completed(todo):
            raw[todo[f]] = f.result()
    return {"solc": SOLC, "slither": SLITHER_VERSION, "contracts": {
        l: {t: {"caught": caught(raw[l, "Bad", t], raw[l, "Good", t]),
                "bad": raw[l, "Bad", t], "good": raw[l, "Good", t]} for t in TOOLS}
        for l in levels}}


def forge():
    with tempfile.TemporaryDirectory() as t:
        shutil.copytree(os.path.join(HERE, "test"), os.path.join(t, "test"))
        for l in os.listdir(CONTRACTS):
            for w in ("Bad", "Good"):
                if (l, w) != ("01-hello", "Bad"):  # does not compile
                    os.makedirs(os.path.join(t, "src", l), exist_ok=True)
                    shutil.copy(os.path.join(CONTRACTS, l, w + ".sol"), os.path.join(t, "src", l, w + ".sol"))
        with open(os.path.join(t, "foundry.toml"), "w") as f:
            f.write('[profile.default]\nsrc = "src"\ntest = "test"\nevm_version = "paris"\noffline = true\nsolc = "%s"\n'
                    % shutil.which("solc"))
        return subprocess.run(["forge", "test"], cwd=t, timeout=TIMEOUT).returncode


def main():
    if SOLC not in run(["solc", "--version"], ROOT).stdout:
        sys.exit("solc must be " + SOLC)
    if run([SLITHER, "--version"], ROOT).stdout.strip() != SLITHER_VERSION:
        sys.exit("slither must be " + SLITHER_VERSION)
    got = analyse()
    for l, r in got["contracts"].items():
        print(l)
        for t in TOOLS:
            good = [x for x in reports(r[t]["good"]) if x["status"] not in ("informational", "optimization")]
            print("  %-13s %s%s" % (t, r[t]["caught"], "; %d on the corrected twin" % len(good) if good else ""))
    bad = 0
    if "--accept" in sys.argv:
        with open(RESULTS, "w") as f:
            json.dump(got, f, indent=1, sort_keys=True)
            f.write("\n")
    else:
        with open(RESULTS) as f:
            if json.load(f) != got:
                print("the results are not those in results.json; see what changed with --accept")
                bad = 1
    if "--no-forge" not in sys.argv:
        bad |= forge()
    sys.exit(1 if bad else 0)


if __name__ == "__main__":
    main()
