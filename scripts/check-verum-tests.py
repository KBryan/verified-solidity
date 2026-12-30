#!/usr/bin/env python3
"""check-verum-tests: run the tests that are written in Verum.

usage: scripts/check-verum-tests.py [FILE.test.verum...]
       scripts/check-verum-tests.py --self-test

Runs every *.test.verum in the repository, or these, with `reachc --test`.
--self-test checks that `reachc --test` notices what it is for: contracts with
a mistake that still verify, other bytecode than the report is about, and a
`forge` that does not say what happened to each test.

Exit codes: 0, all is as it must be; 1, it is not; 2, not used as it says.

Uses `reachc` from PATH, or from `stack` in hs/. Needs `z3`, `solc` and `forge`.
JOBS (4) is how many run at once.
"""

import concurrent.futures
import os
import shutil
import subprocess
import sys
import tempfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
LIMIT = os.path.join(ROOT, "examples", "spending-limit-verum")
FORMS = os.path.join(ROOT, "hs", "t", "verum-test")
JOBS = int(os.environ.get("JOBS", "4"))

RULE = "          allowing this == spender\n"
# Mistakes in the spending limit. The compiler proves each of these programs.
# The test that must fail, or the reason that nothing ran.
FAULTS = {
    "the owner may spend too": (RULE, "          allowing this == spender or this == Owner\n", 1, "test_only_the_spender_spends"),
    # Then there is no such reason in the contract, which is not a failed test.
    "anyone may spend": (RULE, "          allowing true\n", 2, "the contract never refuses with"),
    "the wrong account is paid": ("transfer amount to to", "transfer amount to Owner", 1, "test_only_the_spender_spends"),
    "the period is too short": ("now + period }", "now + (period - 1) }", 1, "test_the_limit_counts_the_whole_period"),
    "the answer is wrong": ("k(limit - total)", "k(limit - amount)", 1, "test_the_limit_counts_the_whole_period"),
    "it is not verified": ("total <= limit, \"a period", "total < limit, \"a period", 2, "is not verified"),
}

# A stand-in for a tool. REAL is where the tool is.
TOOLS = {
    "forge leaves out a result": ("forge", """
r = subprocess.run([REAL] + sys.argv[1:], stdout=subprocess.PIPE)
d = json.loads(r.stdout)
next(iter(d.values()))["test_results"].popitem()
print(json.dumps(d))
sys.exit(r.returncode)
""", "ran 6 tests, and not the 7"),
    "forge crashes": ("forge", "os.kill(os.getpid(), 9)", "gave no results"),
    "forge says nothing": ("forge", "sys.exit(0)", "gave no results"),
    "forge skips a test": ("forge", """
r = subprocess.run([REAL] + sys.argv[1:], stdout=subprocess.PIPE)
print(r.stdout.decode().replace('"Success"', '"Skipped"', 1))
""", "gave no results"),
    "forge fails, although each test passed": ("forge", """
subprocess.run([REAL] + sys.argv[1:])
sys.exit(1)
""", "does not fit its results"),
    "solc gives other bytecode": ("solc", """
if "--standard-json" not in sys.argv:
    os.execv(REAL, [REAL] + sys.argv[1:])
q = sys.stdin.read()
r = subprocess.run([REAL] + sys.argv[1:], input=q.encode(), stdout=subprocess.PIPE)
d = json.loads(r.stdout)
if "emitted.sol" in q:
    b = d["contracts"]["emitted.sol"]["ReachContract"]["evm"]["bytecode"]
    b["object"] = b["object"][:-1] + ("0" if b["object"][-1] != "0" else "1")
print(json.dumps(d))
sys.exit(r.returncode)
""", "other bytecode"),
}


def reachc():
    found = shutil.which("reachc")
    if found:
        return found
    return subprocess.run(["stack", "exec", "--", "which", "reachc"], cwd=os.path.join(ROOT, "hs"), check=True,
                          stdout=subprocess.PIPE, universal_newlines=True).stdout.strip()


def run(compiler, path, env=None):
    r = subprocess.run([compiler, "--test", path], stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                       universal_newlines=True, timeout=600, env=dict(os.environ, **(env or {})))
    return r.returncode, r.stdout


def every():
    names = subprocess.run(["git", "ls-files", "--cached", "--others", "--exclude-standard", "*.test.verum"], cwd=ROOT,
                           check=True, stdout=subprocess.PIPE, universal_newlines=True).stdout.split("\n")
    return [os.path.join(ROOT, n) for n in names if n]


def copy(work, change=None, tests=None):
    os.makedirs(work)
    for name in ("index.verum", "index.test.verum"):
        shutil.copy(os.path.join(LIMIT, name), work)
    for name, edit in (("index.verum", change), ("index.test.verum", tests)):
        if edit:
            path = os.path.join(work, name)
            with open(path) as f:
                text = f.read()
            if text.count(edit[0]) != 1:
                raise SystemExit("this is not once in %s: %s" % (name, edit[0]))
            with open(path, "w") as f:
                f.write(text.replace(*edit))
    return os.path.join(work, "index.test.verum")


def stand_in(work, tool, code):
    folder = os.path.join(work, "bin")
    os.makedirs(folder)
    path = os.path.join(folder, tool)
    with open(path, "w") as f:
        f.write("#!%s\nimport json, os, subprocess, sys\nREAL = %r\n%s\n" % (sys.executable, shutil.which(tool), code))
    os.chmod(path, 0o755)
    return {"PATH": folder + os.pathsep + os.environ["PATH"]}


def self_test(compiler):
    with tempfile.TemporaryDirectory() as tmp:
        cases = []

        def case(name, code, says, change=None, tests=None, tool=None, env=None):
            work = os.path.join(tmp, "case %d" % len(cases))  # with a space
            path = copy(work, change, tests)
            if tool:
                env = stand_in(work, *tool)
            cases.append((name, path, env, code, says))

        case("nothing is wrong", 0, "7 of 7 tests passed")
        # `ffi` stays off, and a filter from elsewhere leaves no test out.
        case("settings from elsewhere", 0, "7 of 7 tests passed", env={"FOUNDRY_FFI": "true", "FOUNDRY_MATCH_TEST": "none"})
        for name, (a, b, code, says) in FAULTS.items():
            case(name, code, says if code == 2 else "FAIL  " + says, change=(a, b))
        for name, (tool, code, says) in TOOLS.items():
            case(name, 2, says, tool=(tool, code))
        # The spender may not spend that much, but this is another reason.
        case("the wrong reason", 1, "refused for another reason: not enough in the treasury (index.verum:39)",
             tests=("spend(shop, 51), { from: spender }, \"not enough in the treasury\"",
                    "spend(shop, 50 + UInt.max / UInt.max), { from: spender }, \"over the limit for this period\""))
        case("what must be refused is accepted", 1, "`Spender.spend` was accepted",
             tests=("spend(shop, 51), { from: spender }", "spend(shop, 50), { from: spender }"))
        case("what must be accepted is refused", 1, "`Spender.spend` was refused: over the limit for this period",
             tests=("spend(app, 30) == limit - 30", "spend(app, 101) == 0"))
        case("a mistake in the test's arithmetic", 1, "in the test itself",
             tests=("limit - 30", "limit - 101"))
        failed = 0
        with concurrent.futures.ThreadPoolExecutor(JOBS) as pool:
            for (name, _, _, code, says), (got, text) in zip(cases, pool.map(lambda c: run(compiler, c[1], c[2]), cases)):
                ok = got == code and says in text
                failed += not ok
                print("%s %s" % ("ok  " if ok else "FAIL", name))
                if not ok:
                    print("expected exit %d and %r, got exit %d and:\n%s" % (code, says, got, text))
        print("%d of %d checks passed" % (len(cases) - failed, len(cases)))
        return 1 if failed else 0


def main(args):
    if any(a.startswith("-") and a != "--self-test" for a in args) or ("--self-test" in args and len(args) > 1):
        print(__doc__)
        return 2
    for t in ("forge", "solc", "z3"):
        if not shutil.which(t):
            print("check-verum-tests: %s is not on PATH" % t, file=sys.stderr)
            return 2
    compiler = reachc()
    if args == ["--self-test"]:
        return self_test(compiler)
    files = args or every()
    if not files:
        print("check-verum-tests: there are no tests", file=sys.stderr)
        return 1
    failed = 0
    with concurrent.futures.ThreadPoolExecutor(JOBS) as pool:
        for path, (code, text) in zip(files, pool.map(lambda f: run(compiler, f), files)):
            failed += code != 0
            print("== %s: %s\n%s" % (os.path.relpath(path, ROOT), "ok" if code == 0 else "exit %d" % code, text))
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
