#!/usr/bin/env python3
"""check-verum-regressions: does each mistake that was found in the verifier,
or in Verum, stay corrected?

usage: scripts/check-verum-regressions.py [--write] [ID...]

research/verum/assurance/regressions.json lists the corrections, and for each
the programs that show it. Each is compiled with `reachc --sol --no-smt-cache`.
What is checked is the meaning of the outcome, not the words of a message:
whether the program is refused, for which category of reason, which claims
fail, that the solver decided them, and that no Solidity is emitted. For some,
the reference interpreter must also find calls that make the claim false.

  --write   update the table in research/verum/assurance/regression-matrix.md;
            without it, a table that is out of date is a failure
  ID        check only these corrections

Exit codes: 0, all pass; 1, a case fails; 2, wrong use; 3, a case could not be
checked, which is not a pass. Uses `reachc` and `verum-interp` from PATH, or
from REACHC and INTERP. Needs `z3` and `solc`.
"""

import concurrent.futures
import json
import os
import shutil
import subprocess
import sys
import tempfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DATA = os.path.join(ROOT, "research", "verum", "assurance", "regressions.json")
MATRIX = os.path.join(ROOT, "research", "verum", "assurance", "regression-matrix.md")
BEGIN, END = "<!-- begin: written by scripts/check-verum-regressions.py --write -->", "<!-- end -->"
PASS, FAIL, INFRASTRUCTURE = "pass", "FAIL", "INFRASTRUCTURE"

# A `z3` that decides nothing, and gives a reason.
SOLVER = """#!/bin/sh
while read -r line; do
  case "$line" in
    *check-sat*) echo unknown ;;
    *:reason-unknown*) echo '(:reason-unknown "%s")' ;;
    *:version*) echo '(:version "4.12.5")' ;;
    *exit*) echo success; exit 0 ;;
    *) echo success ;;
  esac
done
"""
REASONS = {"unknown": "(incomplete (theory arithmetic))", "timeout": "canceled"}


def solver_path(kind, tmp):
    """PATH with another solver, or with none."""
    bin_ = os.path.join(tmp, "bin")
    os.mkdir(bin_)
    if kind == "missing":
        for t in ("solc", "sh"):
            os.symlink(shutil.which(t), os.path.join(bin_, t))
        return bin_
    z3 = os.path.join(bin_, "z3")
    with open(z3, "w") as f:
        f.write(SOLVER % REASONS[kind])
    os.chmod(z3, 0o755)
    return bin_ + os.pathsep + os.environ["PATH"]


def check(case):
    """(result, what a person should read)"""
    with tempfile.TemporaryDirectory() as tmp:
        report = os.path.join(tmp, "diagnostics.json")
        env = dict(os.environ)
        if "solver" in case:
            env["PATH"] = solver_path(case["solver"], tmp)
        cmd = [REACHC, "--sol", "--no-smt-cache", "-o", tmp, "--diagnostics", report, case["program"]]
        try:
            r = subprocess.run(cmd, cwd=ROOT, env=env, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=300)
            with open(report) as f:
                got = json.load(f)
        except (OSError, ValueError, subprocess.TimeoutExpired) as e:
            return INFRASTRUCTURE, "no answer from reachc: %s" % e
        emitted = [f for f in os.listdir(tmp) if f.endswith(".sol")]
    ds = got["diagnostics"]
    if got["outcome"] == "environment_error" and case["outcome"] != "environment_error":
        return INFRASTRUCTURE, ds[0]["message"] if ds else "environment_error"
    if got["outcome"] != case["outcome"]:
        return FAIL, "the outcome is %s, not %s" % (got["outcome"], case["outcome"])
    if case["outcome"] == "success":
        if r.returncode != 0 or not emitted or not got["verified"]:
            return FAIL, "it should verify and be emitted"
        return PASS, ""
    if r.returncode == 0 or emitted or got["verified"]:
        return FAIL, "it is refused, but something was emitted, or the exit status is 0"
    want = case.get("status", None if case["outcome"] == "environment_error" else "failed")
    if want and {d["status"] for d in ds if d["severity"] == "error"} != {want}:
        return FAIL, "the solver's answers are %s, not %s" % (sorted({str(d["status"]) for d in ds}), want)
    if "category" in case and case["category"] not in {d["category"] for d in ds}:
        return FAIL, "the categories are %s, not %s" % (sorted({str(d["category"]) for d in ds}), case["category"])
    missing = set(case.get("claims", [])) - {d["label"] for d in ds}
    if missing:
        return FAIL, "claims that no longer fail: " + ", ".join(sorted(missing))
    if "interpreter" in case:
        try:
            i = subprocess.run([INTERP, "generate", "1", "200", "16", case["program"]], cwd=ROOT,
                               stdout=subprocess.DEVNULL, stderr=subprocess.PIPE, timeout=120)
        except (OSError, subprocess.TimeoutExpired) as e:
            return INFRASTRUCTURE, "no answer from verum-interp: %s" % e
        if i.returncode != 4:
            return FAIL, "the interpreter finds no calls that make the claim false (exit %d)" % i.returncode
    return PASS, ""


def expected(c):
    if c["outcome"] == "success":
        return "verifies"
    what = "refused: `%s`" % c["category"] if "category" in c else "refused: undecided, `%s`" % c["status"]
    if "claims" in c:
        what += " (%s)" % "; ".join(c["claims"])
    if "solver" in c:
        what += ", with a solver that " + {"unknown": "answers `unknown`", "timeout": "runs out of time", "missing": "is not there"}[c["solver"]]
    return what


def table(regressions):
    rows = ["| Correction | Intended property | Commits | Program | Expected of the compiler | Expected when run |", "|---|---|---|---|---|---|"]
    for g in regressions:
        for i, c in enumerate(g["cases"]):
            commits = ", ".join("`%s` (#%d)" % x for x in zip(g["commits"], g["pulls"]))
            first = [g["id"], g["property"], commits or "none: always required"] if i == 0 else ["", "", ""]
            ran = "the interpreter finds the claim false" if "interpreter" in c else "" if c["outcome"] == "success" else "nothing is emitted"
            link = "[`%s`](../../../%s)" % (os.path.basename(c["program"]) if "/verum/" not in c["program"] else c["program"][len("examples/verum/"):], c["program"])
            rows.append("| " + " | ".join(first + [link, expected(c), ran]) + " |")
    return "\n".join(rows)


def main(args):
    write = "--write" in args
    ids = [a for a in args if a != "--write"]
    with open(DATA) as f:
        regressions = json.load(f)["regressions"]
    known = [g["id"] for g in regressions]
    if [i for i in ids if i not in known]:
        print(__doc__)
        print("The corrections are: " + ", ".join(known))
        return 2
    bad = {PASS: 0, FAIL: 0, INFRASTRUCTURE: 0}
    jobs = [(g["id"], c) for g in regressions if not ids or g["id"] in ids for c in g["cases"]]
    with concurrent.futures.ThreadPoolExecutor(int(os.environ.get("JOBS", min(6, os.cpu_count() or 2)))) as ex:
        for (g, c), (result, why) in zip(jobs, ex.map(lambda j: check(j[1]), jobs)):
            bad[result] += 1
            print("%-14s %s: %s%s" % (result, g, c["program"], " [%s solver]" % c["solver"] if "solver" in c else ""))
            if why:
                print("               " + why)
    with open(MATRIX) as f:
        text = f.read()
    before, rest = text.split(BEGIN)
    new = before + BEGIN + "\n" + table(regressions) + "\n" + END + rest.split(END)[1]
    if new != text:
        if write:
            with open(MATRIX, "w") as f:
                f.write(new)
        else:
            print("FAIL           regression-matrix.md is out of date: run this with --write")
            bad[FAIL] += 1
    print("%d passed, %d failed, %d could not be checked" % (bad[PASS], bad[FAIL], bad[INFRASTRUCTURE]))
    return 1 if bad[FAIL] else 3 if bad[INFRASTRUCTURE] else 0


REACHC = shutil.which(os.environ.get("REACHC", "reachc")) or "reachc"
INTERP = shutil.which(os.environ.get("INTERP", "verum-interp")) or "verum-interp"
if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
