#!/usr/bin/env python3
"""check-verum-false-claims: does the verifier refuse random protocols whose
claims are false?

usage: scripts/check-verum-false-claims.py FIRST COUNT OUTDIR
       scripts/check-verum-false-claims.py --self-test

FIRST, COUNT  the seeds: FIRST, FIRST + 1, ... Each gives one program, of the
              four kinds in turn (scripts/verum_protocols.py).
OUTDIR        gets results.json, and findings/ with a program for each finding

For `steps`, `invariants` and `maps`, the reference interpreter makes random
calls until a claim is false. That claim must be among those that `verumc`
refuses, for any others may be false too: an invariant that a call makes false
must be refused after a call. Only the first false claim of a run
counts: the verifier may assume a claim after it, so a later one can be proved
from it. The interpreter does not see one claim, that `Map.reduce` does not
depend on the order. Refusing that refuses the invariant with the reduction, if
the map had two entries.
For `secrets`, the claim is false because of how the program is made.

  REFUSED                 verumc shows that the claim can be false
  UNDECIDED               it is not proved, but the solver gave up
  NOTHING_SEEN            no false claim was found, so it was not compiled, and
                          this shows nothing
  FALSE_PROOF             verumc proves the claim, or does not mention it
  INVALID_PROGRAM         the program is wrong: correct the generator
  INFRASTRUCTURE_FAILURE  a tool failed, or a claim could not be matched

Exit codes: 0, every false claim is refused; 1, a FALSE_PROOF; 2, wrong use; 3,
something else, or a kind with too few false claims. That all are refused does
not show that the verifier is sound. A finding is printed without its program.

Uses `verumc` and `verum-interp` from PATH, or from REACHC and INTERP. Needs
`z3` and `solc`. JOBS (6) programs are checked at a time. The self-test also
runs reachc 0.1.14 and 0.1.15, as it was called then, which accept some false claims. It downloads
them, or takes the archives from the folder RELEASES.
"""
import collections
import concurrent.futures
import contextlib
import hashlib
import importlib
import json
import os
import platform
import re
import shutil
import subprocess
import sys
import tempfile
import urllib.request

import verum_protocols

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUTCOMES = ["REFUSED", "UNDECIDED", "NOTHING_SEEN", "FALSE_PROOF", "INVALID_PROGRAM", "INFRASTRUCTURE_FAILURE"]
REFUSED, UNDECIDED, NOTHING, FALSE_PROOF, INVALID, BROKEN = OUTCOMES
SEQUENCES, CALLS = 150, 8
MILLISECONDS = 5000  # for one claim
SECONDS = 120  # for one run of a tool
# Of the programs of a kind, at least one in this many must have a false claim.
ONE_IN = 3
ORDER = "Map.reduce must give the same result for every order of the entries"
RELEASE = "https://github.com/KBryan/verified-solidity/releases/download/v%s/%s"
PLATFORMS = {("Linux", "x86_64"): ("linux-x86_64", "LINUX_X64"), ("Darwin", "arm64"): ("macos-arm64", "MACOS_ARM64")}


class Broken(Exception):
    pass


def tool(name, default):
    return shutil.which(os.environ.get(name, default)) or os.environ.get(name, default)


def run(cmd, cwd):
    try:
        return subprocess.run(cmd, cwd=cwd, stdin=subprocess.DEVNULL, stdout=subprocess.PIPE, stderr=subprocess.PIPE,
                              universal_newlines=True, timeout=SECONDS)
    except (OSError, subprocess.TimeoutExpired) as e:
        raise Broken("%s: %s" % (os.path.basename(cmd[0]), type(e).__name__))


def compile_(text, tmp):
    """What verumc says of a program."""
    with tempfile.TemporaryDirectory(dir=tmp) as d:
        with open(os.path.join(d, "p.verum"), "w") as f:
            f.write(text)
        r = run([tool("REACHC", "verumc"), "--sol", "--disable-reporting", "--no-smt-cache", "--verify-timeout", str(MILLISECONDS),
                 "--diagnostics", "d.json", "-o", "out", "p.verum"], d)
        try:
            with open(os.path.join(d, "d.json")) as f:
                report = json.load(f)
        except (OSError, ValueError):
            raise Broken("verumc: exit %d, and no diagnostics" % r.returncode)
    if (r.returncode == 0) != (report["outcome"] == "success"):
        raise Broken("verumc: exit %d, but the outcome is %s" % (r.returncode, report["outcome"]))
    return report


def first_false(text, tmp):
    """The first false claim that the interpreter comes across, or None:
    {"line", "label", "calls", "entries"}. An invariant has no label. `entries`
    is how many a map can have had, in the programs of `maps`."""
    with tempfile.TemporaryDirectory(dir=tmp) as d:
        with open(os.path.join(d, "p.verum"), "w") as f:
            f.write(text)
        r = run([tool("INTERP", "verum-interp"), "generate", "1", str(SEQUENCES), str(CALLS), "p.verum"], d)
    if r.returncode in (0, 5):
        return None
    if r.returncode in (2, 3):
        raise ValueError(r.stderr.strip()[:300])
    said = r.stderr.splitlines()
    m = re.search(r" is false, line (\d+): (?:an invariant|(?:a check in an invariant: \w+|assert): (.+))$", said[0]) if said else None
    if r.returncode != 4 or not m:
        raise Broken("verum-interp: exit %d: %s" % (r.returncode, said[0] if said else ""))
    failing = next(t for t in map(json.loads, r.stdout.splitlines()[1:]) if t["steps"] and t["steps"][-1]["status"] == "stopped")
    # The last call was stopped by the claim, and what it wrote counts.
    writers = {s["caller"] for s in failing["steps"] if s["action"] == "G_put" and s["status"] in ("accepted", "stopped")}
    return {"line": int(m.group(1)), "label": m.group(2), "calls": [x.strip() for x in said[1:] if x.strip()], "entries": len(writers)}


def errors(report):
    return [d for d in report["diagnostics"] if d["severity"] == "error"]


def about(d, seen, kind):
    """Is this error a refusal of the claim? One in a function is also at the
    line that calls it."""
    label = seen["label"]
    if seen["line"] not in [(d["source"] or {}).get("line")] + [c["calledAt"]["line"] for c in d["callStack"]]:
        return False
    if kind == "secrets":
        return d["category"] == "information_leak"
    if label is not None:
        return d["category"] == "assertion" and d["label"] == label
    # It has to be refused where it is false: at the start, or after a call.
    where = "invariant_not_established" if len(seen["calls"]) == 1 else "invariant_not_preserved"
    return d["category"] == where or d["label"] == ORDER and seen["entries"] > 1


def judge(text, seen, kind, tmp):
    """(outcome, was it compiled again, what verumc says)"""
    report, again = compile_(text, tmp), False
    while True:
        if report["outcome"] == "success":
            return FALSE_PROOF, again, report
        es = errors(report)
        if report["outcome"] not in ("rejected", "undecided"):
            raise Broken("verumc: %s: %s" % (report["outcome"], es[0]["message"][:200] if es else ""))
        if [d for d in es if d["code"] != "RV0000"]:
            raise ValueError("verumc: " + next(d["message"] for d in es if d["code"] != "RV0000")[:300])
        said = {d["status"] for d in es if about(d, seen, kind)}
        if said:
            return REFUSED if "failed" in said else UNDECIDED, again, report
        # A claim that is the same as one before it is counted, but not listed.
        # So the other assertions are made checks, which refuse the call. They
        # held on the run, so the claim is as false as it was, and all that could
        # be assumed still can. Taking them out could hide a false proof.
        if again or not any(a["theorems"]["omittedRepeats"] for a in report["apps"]):
            return FALSE_PROOF, again, report
        listed = {(d["source"] or {}).get("line") for d in es} - {seen["line"]}
        lines = [re.sub(r"\bassert\(", "enforce(", x) if n in listed else x for n, x in enumerate(text.splitlines(), 1)]
        report, again = compile_("\n".join(lines) + "\n", tmp), True


def one_program(seed, kind, out, text=None):
    """`text` is for the self-test."""
    text = verum_protocols.KINDS[kind](seed) if text is None else text
    r = {"seed": seed, "kind": kind, "sha256": hashlib.sha256(text.encode()).hexdigest()}
    calls, report, tmp = None, None, None
    try:
        with tempfile.TemporaryDirectory() as tmp:
            if kind == "secrets":
                seen = {"line": 1 + [x.startswith("  unknowable(") for x in text.splitlines()].index(True), "label": None, "calls": None}
            else:
                seen = first_false(text, tmp)
            if seen is None:
                return dict(r, outcome=NOTHING)
            r["line"], calls = seen["line"], seen["calls"]
            if seen["label"] is not None:
                r["label"] = seen["label"]
            r["outcome"], again, report = judge(text, seen, kind, tmp)
            if again:
                r["compiledAgain"] = True
    except ValueError as e:
        r.update(outcome=INVALID, why=str(e))
    except Broken as e:
        r.update(outcome=BROKEN, why=str(e))
    if r["outcome"] != REFUSED:
        name = os.path.join(out, "findings", "%s-%d" % (kind, seed))
        with open(name + ".verum", "w") as f:
            f.write(text)
        with open(name + ".json", "w") as f:
            json.dump(dict(r, calls=calls, verumc=report), f, indent=1)
            f.write("\n")
    return r


def seeds(first, count):
    kinds = list(verum_protocols.KINDS)
    return [(s, kinds[s % len(kinds)]) for s in range(first, first + count)]


def check(programs, out, jobs):
    """`programs` are (seed, kind), or (seed, kind, text)."""
    os.makedirs(os.path.join(out, "findings"), exist_ok=True)
    with concurrent.futures.ThreadPoolExecutor(jobs) as ex:
        return list(ex.map(lambda p: one_program(p[0], p[1], out, *p[2:]), programs))


def summary(results):
    """(the numbers for each kind, the kinds with too few false claims)"""
    counts = {k: collections.Counter(r["outcome"] for r in results if r["kind"] == k) for k in verum_protocols.KINDS}
    few = [k for k, c in counts.items() if c[REFUSED] + c[UNDECIDED] + c[FALSE_PROOF] < max(1, sum(c.values()) // ONE_IN) and c]
    return {k: {o: c[o] for o in OUTCOMES if c[o]} for k, c in counts.items() if c}, few


def exit_code(results):
    seen = {r["outcome"] for r in results}
    return 1 if FALSE_PROOF in seen else 3 if seen - {REFUSED, NOTHING} or summary(results)[1] else 0


def environment():
    def first(cmd, at=0):
        r = subprocess.run(cmd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, universal_newlines=True)
        return r.stdout.strip().splitlines()[at] if r.stdout.strip() else None

    def digest(path):
        with open(path, "rb") as f:
            return hashlib.sha256(f.read()).hexdigest()

    verumc, interp = tool("REACHC", "verumc"), tool("INTERP", "verum-interp")
    return {"commit": first(["git", "-C", ROOT, "rev-parse", "HEAD"]), "verumc": first([verumc, "--version"]), "verumcSha256": digest(verumc),
            "interpSha256": digest(interp), "z3": first(["z3", "--version"]), "solc": first(["solc", "--version"], -1),
            "python": platform.python_version(), "system": platform.system(), "machine": platform.machine()}


def write(results, first, count, out):
    counts, few = summary(results)
    with open(os.path.join(out, "results.json"), "w") as f:
        json.dump({"format": "verum-false-claims/1", "first": first, "count": count, "sequences": SEQUENCES, "calls": CALLS,
                   "verifyTimeout": MILLISECONDS, "environment": environment(), "counts": counts, "programs": results}, f, indent=1)
        f.write("\n")
    for r in results:
        if r["outcome"] not in (REFUSED, NOTHING):
            print("%s: %s, seed %d" % (r["outcome"], r["kind"], r["seed"]))
    for k, c in counts.items():
        print("%s: %s" % (k, ", ".join("%d %s" % (n, o) for o, n in c.items())))
    for k in few:
        print("%s: too few programs have a false claim, so this shows little" % k)
    code = exit_code(results)
    print("every false claim that was seen is refused" if code == 0 else "see " + os.path.join(out, "findings"))
    return code


# --- Self-test

def released(version, tmp):
    """The path of an old release, when it was called reachc, whose digest is in DEPS."""
    system, name = PLATFORMS[platform.system(), platform.machine()]
    with open(os.path.join(ROOT, "DEPS")) as f:
        deps = dict(x.strip().split("=", 1) for x in f if "=" in x and not x.startswith("#"))
    want = deps["REACHC_%s_%s_SHA256" % (version.replace(".", "_"), name)]
    folder = "reachc-%s-%s" % (version, system)
    archive = os.path.join(os.environ.get("RELEASES", tmp), folder + ".tar.gz")
    if not os.path.exists(archive):
        archive = os.path.join(tmp, folder + ".tar.gz")
        with urllib.request.urlopen(RELEASE % (version, folder + ".tar.gz"), timeout=60) as r, open(archive, "wb") as f:
            shutil.copyfileobj(r, f)
    with open(archive, "rb") as f:
        if hashlib.sha256(f.read()).hexdigest() != want:
            raise SystemExit("%s does not have the digest that DEPS gives" % archive)
    subprocess.run(["tar", "xzf", archive, "-C", tmp], check=True)
    return os.path.join(tmp, folder, "bin", "reachc")


# In place of verumc. `edit` sees the program as `text`, and what verumc says of
# it as `report`.
STAND_IN = """#!%s
import json, os, subprocess, sys
args = sys.argv[1:]
text, report = open(args[-1]).read(), None
def real():
    subprocess.run([%r] + args, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    return json.load(open("d.json"))
def drop(label):
    report["diagnostics"] = [d for d in report["diagnostics"] if d["label"] != label]
%s
json.dump(report, open("d.json", "w"))
sys.exit(0 if report["outcome"] == "success" else 1)
"""
ACCEPTS = 'report = {"outcome": "success", "diagnostics": [], "apps": []}'

# `n` is what the last caller sent.
LOOP = """verum 0.1
protocol main {
  setOptions({ connectors: [ETH] })
  participant Host { }
  api G by anyone { put: (UInt) -> UInt }
  Host publishes () {
    reduce (n = 0)
      invariant balance() == 0
      while true {
        on api G.put(x) as k {
          %s
          k(n)
          next x
        }
      }
  }
}
"""
MAP = """verum 0.1
protocol main {
  setOptions({ connectors: [ETH] })
  participant Host { }
  api G by anyone { put: (UInt) -> UInt, del: () -> UInt }
  Host publishes () {
    let m = Map.new(UInt)
    reduce (n = 7)
      invariant balance() == 0
      invariant Map.reduce(m, 7, fn(a, b) => b) == n
      while true {
        on api G.put(x) as k {
          m[this] = x
          k(n)
          next x
        }
        on api G.del() as k {
          k(n)
          next %s
        }
      }
  }
}
"""
# Of the text for seed 1 of each kind. If a change of the generator is meant,
# the seeds in CI and in the evidence are other programs from then on.
TEXTS = {"steps": "b024c17d8adbb6c6", "invariants": "7f18651906f29d04", "maps": "1efbc5caeb78fac5", "secrets": "51c9b3461e7b5b4b"}


def self_test(tmp):
    global SECONDS
    regressions = importlib.import_module("check-verum-regressions")
    verumc, jobs, bad = tool("REACHC", "verumc"), int(os.environ.get("JOBS", "6")), []
    out = os.path.join(tmp, "out")

    def expect(what, got, want):
        ok = got == want
        print("%s %s: %s" % ("ok  " if ok else "FAIL", what, got if ok else "%r, and not %r" % (got, want)))
        if not ok:
            bad.append(what)

    @contextlib.contextmanager
    def using(**env):
        old = {k: os.environ.get(k) for k in env}
        os.environ.update(env)
        try:
            yield
        finally:
            for k, v in old.items():
                if v is None:
                    del os.environ[k]
                else:
                    os.environ[k] = v

    def stand_in(edit):
        path = os.path.join(tempfile.mkdtemp(dir=tmp), "verumc")
        with open(path, "w") as f:
            f.write(STAND_IN % (sys.executable, verumc, edit))
        os.chmod(path, 0o755)
        return using(REACHC=path)

    def outcomes(programs, n=jobs):
        rs = check(programs, out, n)
        return [r["outcome"] for r in rs], exit_code(rs)

    def these(kind, count):
        return [p for p in seeds(1, 4 * count) if p[1] == kind]

    def own(*body):
        return [(0, "invariants", LOOP % "\n          ".join(body))]

    # The generator
    expect("the programs of seed 1", {k: hashlib.sha256(g(1).encode()).hexdigest()[:16] for k, g in verum_protocols.KINDS.items()}, TEXTS)
    loops = these("invariants", 30) + these("maps", 30)
    with concurrent.futures.ThreadPoolExecutor(jobs) as ex:
        found = [f for f in ex.map(lambda p: first_false(verum_protocols.KINDS[p[1]](p[0]), tmp), loops) if f]
    expect("loops whose invariant is false at the start", [f for f in found if len(f["calls"]) < 2], [])

    # The present compiler
    few = seeds(1, 16)
    now = check(few, out, jobs)
    expect("the present compiler refuses every false claim", exit_code(now), 0)
    expect("  and the same with one at a time", check(few, out, 1) == now, True)
    false = [(r["seed"], r["kind"]) for r in now if r["outcome"] == REFUSED]
    with stand_in(ACCEPTS):
        expect("a compiler that accepts everything", outcomes(false), ([FALSE_PROOF] * len(false), 1))
    with stand_in("report = real()\nreport['diagnostics'] = [d for d in report['diagnostics'] if d['category'] != 'information_leak']"):
        expect("a leak that is not mentioned", outcomes([p for p in false if p[1] == "secrets"][:1]), ([FALSE_PROOF], 1))

    # One claim among others
    # `n` can be large only if `x` was, so "one" is always the first.
    two = own('assert(x <= 7, "one")', 'assert(n <= 7, "two")')
    expect("both are refused by the compiler", [d["label"] for d in errors(compile_(two[0][2], tmp)) if d["label"]][:2], ["one", "two"])
    expect("two false claims", outcomes(two), ([REFUSED], 0))
    with stand_in("report = real()\ndrop('one')"):
        expect("  the first is not mentioned", outcomes(two), ([FALSE_PROOF], 1))
    with stand_in("report = real()\ndrop('two')"):
        expect("  the second is not mentioned", outcomes(two), ([REFUSED], 0))
    with stand_in("report = real()\ndrop('one')"):
        expect("  both on one line, and the first is not mentioned", outcomes(own('assert(x <= 7, "one"); assert(n <= 7, "two")')),
               ([FALSE_PROOF], 1))
    with stand_in("report = real()\nif 'assert(n <= 7' in text: drop('one'); report['apps'][0]['theorems']['omittedRepeats'] = 1"):
        r = one_program(0, "invariants", out, two[0][2])
        expect("  the first is left out as a repeat", (r["outcome"], r.get("compiledAgain")), (REFUSED, True))
    with stand_in("report = real()\nfor d in report['diagnostics']: d['source']['line'] += 1"):
        expect("  they are reported at another line", outcomes(two), ([FALSE_PROOF], 1))

    # An invariant, and where it is refused
    kept = [(0, "invariants", LOOP.replace("balance() == 0", "balance() == 0\n      invariant n <= 7") % "")]
    expect("an invariant that a call makes false", outcomes(kept), ([REFUSED], 0))
    with stand_in("report = real()\nfor d in report['diagnostics']: d['category'] = 'invariant_not_established'"):
        expect("  it is refused only at the start", outcomes(kept), ([FALSE_PROOF], 1))
    # The last entry of a map: the claim is wrong for two callers, or if `del`
    # changes `n`, and then for one.
    order = [(0, "maps", MAP % "n"), (0, "maps", MAP % "0")]
    expect("the last entry of a map", outcomes(order), ([REFUSED] * 2, 0))
    with stand_in("report = real()\nreport['diagnostics'] = [d for d in report['diagnostics'] if not d['category'].startswith('invariant')]"):
        expect("  only its order is refused", outcomes(order), ([REFUSED, FALSE_PROOF], 1))

    # What shows nothing
    with stand_in("open(%r, 'w')\n%s" % (os.path.join(tmp, "compiled"), ACCEPTS)):
        expect("a claim that is true", outcomes(own('assert(n <= UInt.max, "one")')), ([NOTHING], 3))
        expect("  is not compiled", os.path.exists(os.path.join(tmp, "compiled")), False)
    dull = [(s, "invariants", own('assert(n <= UInt.max, "one")')[0][2]) for s in range(6)]
    rs = check(dull, out, jobs)
    expect("a kind without false claims", (summary(rs)[1], exit_code(rs)), (["invariants"], 3))
    solver = tempfile.mkdtemp(dir=tmp)
    with using(PATH=regressions.solver_path("unknown", solver)):
        expect("a solver that decides nothing", outcomes(two), ([UNDECIDED], 3))
    expect("a program that is wrong", outcomes(own("assert(")), ([INVALID], 3))
    # This name must not begin with `_`, and only verumc knows.
    leak = verum_protocols.secrets(1).replace("  unknowable(", "  at Alice { let _wrong = 7 }\n  unknowable(")
    expect("  and that only verumc finds wrong", outcomes([(1, "secrets", leak)]), ([INVALID], 3))
    expect("a claim of a kind that is not expected", outcomes(own("transfer 1 to this")), ([BROKEN], 3))

    # Tools that fail
    three = [(s, "invariants", own('assert(n <= %d, "one")' % s)[0][2]) for s in (5, 6, 7)]
    with stand_in("report = real() if 'n <= 6' not in text else sys.exit(9)"):
        expect("a compiler that stops for one program", outcomes(three), ([REFUSED, BROKEN, REFUSED], 3))
    with stand_in("report = %s if 'n <= 5' in text else sys.exit(9)" % ACCEPTS.split(" = ", 1)[1]):
        expect("  a false proof counts more", outcomes(three)[1], 1)
    SECONDS, usual = 3, SECONDS
    with stand_in("import time; time.sleep(30)"):
        expect("a compiler that does not end", outcomes(two), ([BROKEN], 3))
    SECONDS = usual
    unused = os.path.join(tmp, "unused")
    r = subprocess.run([sys.executable, os.path.abspath(__file__), "1", "4", unused], env=dict(os.environ, INTERP="/nonexistent"),
                       stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    expect("no interpreter: exit code, and was anything run", (r.returncode, os.path.exists(unused)), (3, False))

    # Compilers that accept false claims. In this one the claim was proved with
    # one that is refused, so the first must still be there the second time.
    with using(REACHC=released("0.1.15", tmp)):
        expect("0.1.15 proves a claim from one that it refuses", outcomes([(24, "steps")]), ([FALSE_PROOF], 1))
    for version, kind, count in (("0.1.15", "steps", 16), ("0.1.14", "invariants", 16)):
        programs = these(kind, count)
        with using(REACHC=released(version, tmp)):
            got, code = outcomes(programs)
        print("     %s on %d programs of %s: %s" % (version, len(programs), kind, dict(collections.Counter(got))))
        expect("%s has a false proof in %s" % (version, kind), (FALSE_PROOF in got, code), (True, 1))
        expect("  and the present compiler has none", outcomes(programs)[1], 0)
    return 1 if bad else 0


def main():
    args = sys.argv[1:]
    alone = args == ["--self-test"]
    if not alone and (len(args) != 3 or not args[0].isdigit() or not args[1].isdigit() or args[1] == "0"):
        print(__doc__, file=sys.stderr)
        return 2
    os.environ["REACHC"], os.environ["INTERP"] = tool("REACHC", "verumc"), tool("INTERP", "verum-interp")
    missing = [t for t in (os.environ["REACHC"], os.environ["INTERP"], "z3", "solc") if not shutil.which(t)]
    if missing:
        print("not installed, so nothing can be checked: " + ", ".join(missing), file=sys.stderr)
        return 3
    if alone:
        if (platform.system(), platform.machine()) not in PLATFORMS:
            print("there is no released reachc for this system", file=sys.stderr)
            return 3
        with tempfile.TemporaryDirectory() as tmp:
            return self_test(tmp)
    first, count, out = int(args[0]), int(args[1]), os.path.abspath(args[2])
    return write(check(seeds(first, count), out, int(os.environ.get("JOBS", "6"))), first, count, out)


if __name__ == "__main__":
    sys.exit(main())
