#!/usr/bin/env python3
"""check-verum-smartbugs: what Verum does with a sample of the vulnerabilities
in SmartBugs Curated.

usage: scripts/check-verum-smartbugs.py [--accept]

Each directory of research/verum/evidence/smartbugs/ports is one contract of
the sample (see PROTOCOL.md there), with some of:

  mistake.verum    the port, with the mistake
  corrected.verum  the same, without it; must verify
  refused.verum    an attempt to write the mistake; must be refused
  port.verum       the port, where the mistake cannot be written; must verify

A program with `//@` lines is also compiled with them switched on; they state
the property that the mistake breaks. The outcome follows from the results, and
must be the one in outcomes.json; --accept rewrites it. secrecy/ is compiled
too: small programs that probe `unknowable`. Then test/Attacks.t.sol attacks
the emitted Solidity (skipped, with a notice, when forge is not installed).

Uses `reachc` from PATH, or from `stack exec` in hs/. Needs z3 and solc. JOBS is
how many programs compile at once (default 6).
"""

import concurrent.futures
import glob
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
HERE = os.path.join(ROOT, "research", "verum", "evidence", "smartbugs")
OUTCOMES = os.path.join(HERE, "outcomes.json")


def reachc():
    found = shutil.which("reachc")
    if found:
        return found
    return subprocess.run(["stack", "exec", "--", "which", "reachc"], cwd=os.path.join(ROOT, "hs"),
                          capture_output=True, text=True, check=True).stdout.strip()


def compile_(exe, out, path, stated):
    """`verified`, or why it was rejected."""
    with open(path) as f:
        src = f.read()
    name = os.path.relpath(path, HERE)[:-len(".verum")].replace(os.sep, "-") + ("-stated" if stated else "")
    d = os.path.join(out, name)
    os.makedirs(d)
    with open(os.path.join(d, "in.verum"), "w") as f:
        f.write(src.replace("//@ ", "") if stated else src)
    subprocess.run([exe, "--disable-reporting", "--sol", "--diagnostics", "d.json", "--dir-dot-reach", ".reach",
                    "-o", ".", "in.verum"], cwd=d, capture_output=True, timeout=300)
    with open(os.path.join(d, "d.json")) as f:
        r = json.load(f)
    sol = glob.glob(os.path.join(d, "*.sol"))
    if r["outcome"] == "success" and r["verified"] and len(sol) == 1:
        return "verified"
    if r["outcome"] != "rejected" or sol:
        raise RuntimeError("%s: %s" % (name, r["outcome"]))
    e = next(x for x in r["diagnostics"] if x["severity"] == "error")
    why = " ".join((e["label"] or e["message"]).split())
    if e["category"] == "information_leak":
        # `_s/61` is the program's `_s`. The number is the compiler's own, and
        # changes when anything before it does.
        why = re.sub(r"(?<=[\w$])/\d+", "", why)
    return "%s: %s" % (e["category"], why[:120])


def outcome(name, r):
    for k, v in r.items():
        if (k.startswith(("corrected", "port")) and v != "verified") or (k == "refused" and v == "verified"):
            raise RuntimeError("%s: %s is %s" % (name, k, v))
    if "mistake" in r:
        if r["mistake"] != "verified":
            return "rejected"
        return "rejected if stated" if r.get("mistake, stated", "verified") != "verified" else "accepted"
    return "impossible" if "port" in r else "not expressible"


def differences(want, got, where=""):
    """What is not as recorded, one line for each."""
    if isinstance(want, dict) and isinstance(got, dict):
        return [d for k in sorted(set(want) | set(got))
                for d in differences(want.get(k), got.get(k), where + (" / " if where else "") + k)]
    return [] if want == got else ["%s: recorded %s, but got %s" % (where, want, got)]


def main():
    exe = reachc()
    with tempfile.TemporaryDirectory() as out:
        todo = []
        for p in sorted(glob.glob(os.path.join(HERE, "ports", "*", "*.verum")) + glob.glob(os.path.join(HERE, "secrecy", "*.verum"))):
            with open(p) as f:
                variants = [False, True] if "//@ " in f.read() else [False]
            todo += [(p, v) for v in variants]
        with concurrent.futures.ThreadPoolExecutor(int(os.environ.get("JOBS", "6"))) as pool:
            results = list(pool.map(lambda t: compile_(exe, out, *t), todo))
        ports, secrecy = {}, {}
        for (p, stated), r in zip(todo, results):
            d, f = os.path.split(p)
            f = f[:-len(".verum")]
            if os.path.basename(d) == "secrecy":
                secrecy[f] = r
            else:
                ports.setdefault(os.path.basename(d), {})[f + (", stated" if stated else "")] = r
        got = {"ports": {k: {"outcome": outcome(k, r), "results": r} for k, r in ports.items()}, "secrecy": secrecy}
        for k, r in got["ports"].items():
            print("%-42s %s" % (k, r["outcome"]))
        for k, r in secrecy.items():
            print("secrecy: %-33s %s" % (k, r))
        bad = 0
        if "--accept" in sys.argv:
            with open(OUTCOMES, "w") as f:
                json.dump(got, f, indent=1, sort_keys=True)
                f.write("\n")
        else:
            with open(OUTCOMES) as f:
                wrong = differences(json.load(f), got)
            for d in wrong:
                print("FAIL " + d)
            if wrong:
                print("the results are not those in outcomes.json")
                bad = 1
        if not shutil.which("forge"):
            print("forge not installed; skipping the attacks")
            sys.exit(bad)
        w = os.path.join(out, "foundry")
        shutil.copytree(os.path.join(HERE, "test"), os.path.join(w, "test"))
        os.makedirs(os.path.join(w, "src"))
        for k in ports:
            for v in ("port", "mistake"):
                for sol in glob.glob(os.path.join(out, "ports-%s-%s" % (k, v), "*.sol")):
                    shutil.copy(sol, os.path.join(w, "src", k + ".sol"))
        with open(os.path.join(w, "foundry.toml"), "w") as f:
            f.write('[profile.default]\nsrc = "src"\ntest = "test"\nout = "out"\nevm_version = "paris"\nvia_ir = true\n'
                    'optimizer = true\nignored_warnings_from = ["src"]\noffline = true\nsolc = "%s"\n'
                    'fs_permissions = [{ access = "read", path = "./out" }]\n' % shutil.which("solc"))
        sys.stdout.flush()
        bad |= subprocess.run(["forge", "test"], cwd=w).returncode
    sys.exit(1 if bad else 0)


if __name__ == "__main__":
    main()
