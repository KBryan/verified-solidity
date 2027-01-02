#!/usr/bin/env python3
"""Check that every guard in the Verum playground matters, and that something notices.

usage: check-verum-guards.py [OUTDIR]
       check-verum-guards.py --self-test

For each `check(...)`, `enforce(...)`, `allowing ...` and `api A by P` in
examples/verum/*/index.verum, this replaces that one condition by `true` (`P`
by `anyone`, and a rule by `this == this`, as Verum refuses `allowing true` where
another check decides on the caller) and finds out what notices: the verifier,
a behavioural test, or nothing. (The verifier refuses `this == this` itself,
because it refuses no account, so it notices the loss of every rule.) The result must match the ledger,
examples/verum/foundry-test/guards.json, in which "nothing" needs a reason.

The ledger can also list `mistakes`, for what is wrong without a guard being
gone, such as paying the wrong account. Each names a contract and replaces the
text `from`, which must occur once, by `to`. Its result must match in the same way.

It also checks that every function of every contract that can change state has a
row in examples/verum/foundry-test/test/Authority.t.sol.

OUTDIR is the directory that scripts/check-verum-playground.sh filled. Without
it, that script runs first. Needs the same tools, and forge.
"""

import glob
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
from collections import Counter
from concurrent.futures import ThreadPoolExecutor

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PLAY = os.path.join(ROOT, "examples", "verum")
LEDGER = os.path.join(PLAY, "foundry-test", "guards.json")
AUTHORITY = os.path.join(PLAY, "foundry-test", "test", "Authority.t.sol")
REASONS = ("redundant", "off-chain")


class Broken(Exception):
    """The check itself did not work, which is never a result about a guard."""


def blank(src):
    """`src` with comments and strings replaced by spaces, at the same offsets."""
    pat = r'"(?:\\.|[^"\\\n])*"|//[^\n]*|/\*.*?\*/'
    return re.sub(pat, lambda m: re.sub(r"[^\n]", " ", m.group()), src, flags=re.S)


def find_guards(src):
    """(start, end, function, normalised text, occurrence) for each guard."""
    code, out, seen = blank(src), [], Counter()
    for m in re.finditer(r"(?<![\w.])(check|enforce)\s*\(", code):
        i, depth = m.end(), 1
        while depth:
            if i >= len(code):
                raise Broken("unbalanced parentheses after offset %d" % m.start())
            depth += {"(": 1, ")": -1}.get(code[i], 0)
            i += 1
        text = " ".join(src[m.start():i].split())
        seen[text] += 1
        out.append((m.start(), i, m.group(1), text, seen[text]))
    # Who may call: the condition ends at the next clause. `allowing true` is
    # not a guard: it says that anyone may.
    for m in re.finditer(r"(?<![\w.])allowing\s+", code):
        i, depth = m.end(), 0
        while depth or not re.match(r"\s+(checking|paying|within|as)\b", code[i:]):
            if i >= len(code):
                raise Broken("no clause after `allowing` at offset %d" % m.start())
            depth += {"(": 1, "[": 1, "{": 1, ")": -1, "]": -1, "}": -1}.get(code[i], 0)
            i += 1
        text = " ".join(src[m.start():i].split())
        if text != "allowing true":
            seen[text] += 1
            out.append((m.start(), i, "allowing", text, seen[text]))
    # So does the declaration of an `api` that names a participant.
    for m in re.finditer(r"(?<![\w.])api\s+\w+\s+by\s+(\w+)(?=\s*\{)", code):
        if m.group(1) not in ("anyone", "rule"):
            text = " ".join(m.group().split())
            seen[text] += 1
            out.append((m.start(1), m.end(1), "by", text, seen[text]))
    return sorted(out)


def without(src, guard):
    open_ = {"allowing": "allowing this == this", "by": "anyone"}.get(guard[2], guard[2] + "(true)")
    return src[: guard[0]] + open_ + src[guard[1]:]


def compile_program(verumc, src, d):
    """Compile the text `src` in `d`: (diagnostics, path of the Solidity or None)."""
    os.makedirs(d)
    with open(os.path.join(d, "index.verum"), "w") as f:
        f.write(src)
    diag = os.path.join(d, "diagnostics.json")
    subprocess.run(
        [verumc, "--disable-reporting", "--sol", "--diagnostics", diag,
         "--dir-dot-reach", os.path.join(d, ".reach"), "-o", os.path.join(d, "out"), "index.verum"],
        cwd=d, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    try:
        with open(diag) as f:
            doc = json.load(f)
    except (OSError, ValueError) as e:
        raise Broken("no diagnostics: %s" % e)
    sol = glob.glob(os.path.join(d, "out", "*.sol"))
    if doc["outcome"] == "success" and not (doc["verified"] and len(sol) == 1):
        raise Broken("success without one verified contract")
    if doc["outcome"] != "success" and sol:
        raise Broken("Solidity was emitted for a program that did not verify")
    return doc, (sol[0] if sol else None)


def run_tests(project, pattern):
    """Did a test matching `pattern` fail? Raises unless at least one test ran."""
    p = subprocess.run(["forge", "test", "--json", "--match-contract", pattern],
                       cwd=project, stdout=subprocess.PIPE, stderr=subprocess.PIPE, universal_newlines=True)
    results = None
    for line in p.stdout.splitlines():
        if line.startswith("{"):
            try:
                results = json.loads(line)
            except ValueError:
                pass
    tests = [t["status"] for suite in (results or {}).values()
             if isinstance(suite, dict) for t in suite.get("test_results", {}).values()]
    if not tests:
        raise Broken("no test ran for %s: %s" % (pattern, (p.stderr or p.stdout)[-600:]))
    failed = "Failure" in tests
    if failed == (p.returncode == 0):
        raise Broken("forge's exit status does not match its results")
    return failed


def replace_contract(base, project, contract, sol):
    """A copy of the built Foundry project in which `contract` is `sol`."""
    shutil.copytree(base, project)
    shutil.copy(sol, os.path.join(project, "src", contract + ".sol"))
    return project


def tests_that_fail(project, prefix):
    out = []
    if run_tests(project, "^(Corrected)?%s(Limit)?(Test|Balance|Authority|Liveness)$" % prefix):
        out.append("behaviour")
    if run_tests(project, "^%sDifferential$" % prefix):
        out.append("differential")
    return out


def stable(text):
    """Some names in obligations are numbered by the compiler."""
    if text is None:
        return None
    return re.sub(r"\bv\d+\b", "v_", re.sub(r"\bapi\d+\b", "api_", re.sub(r"(?<=[\w$])/\d+", "", text)))


def with_mistake(src, m):
    if src.count(m["from"]) != 1 or m["from"] == m["to"]:
        raise Broken("%s: %s: `from` must occur once, and differ from `to`" % (m["contract"], m["mistake"]))
    return src.replace(m["from"], m["to"])


def observe(verumc, base, prefix, entry, src, d):
    """What notices the change that `entry` names and `src` has, as a ledger entry."""
    contract = entry["contract"]
    doc, sol = compile_program(verumc, src, d)
    errors = [x for x in doc["diagnostics"] if x["severity"] == "error"]
    if doc["outcome"] == "rejected":
        e = errors[0]
        entry.update(caught_by="verifier", category=e["category"],
                     source=(e["source"] or {}).get("excerpt"), obligation=stable(e["obligation"]))
    elif doc["outcome"] == "success":
        failing = tests_that_fail(replace_contract(base, os.path.join(d, "foundry"), contract, sol), prefix)
        shutil.rmtree(os.path.join(d, "foundry"))
        entry.update({"caught_by": "tests", "tests": failing} if failing else {"caught_by": "none"})
    elif doc["outcome"] == "undecided":
        entry.update(caught_by="undecided")
    else:
        raise Broken("outcome %s" % doc["outcome"])
    return entry


def key(e):
    return e["contract"], e.get("guard") or e["mistake"], e.get("occurrence", 0)


def compare(ledger, observed):
    """Problems, as text. Empty if the ledger describes exactly what was observed."""
    out = []
    for k, n in Counter(map(key, ledger)).items():
        if n > 1:
            out.append("%s: %s (%d): %d ledger entries" % (k + (n,)))
    book = {key(e): e for e in ledger}
    for e in observed:
        want = book.pop(key(e), None)
        if want is None:
            out.append("no ledger entry; observed:\n%s" % json.dumps(e, indent=2))
            continue
        notes = {"reason", "explanation", "from", "to"}
        if {k: v for k, v in want.items() if k not in notes} != e:
            out.append("the ledger says\n%s\nbut observed\n%s" % (json.dumps(want, indent=2), json.dumps(e, indent=2)))
        if want.get("caught_by") == "none" and (
                want.get("reason") not in REASONS or not want.get("explanation", "").strip()):
            out.append("%s: %s: nothing notices, so `reason` (%s) and `explanation` are needed"
                       % (key(e)[:2] + (" or ".join(REASONS),)))
    for k in book:
        out.append("%s: %s (%d): the ledger has it, but no program does" % k)
    return out


def signature(f):
    def t(i):
        if i["type"].startswith("tuple"):
            return "(" + ",".join(map(t, i["components"])) + ")" + i["type"][5:]
        return i["type"]
    return f["name"] + "(" + ",".join(map(t, f["inputs"])) + ")"


def missing_rows(abis, table):
    """(contract, function) pairs that change state and have no authority row."""
    code = re.sub(r"//[^\n]*|/\*.*?\*/", "", table, flags=re.S)
    rows = set(re.findall(r'\brow\(\s*"([^"]+)",\s*"([^"]+)"', code))
    need = {(c, signature(f)) for c, abi in abis.items() for f in abi
            if f["type"] == "function" and f["stateMutability"] not in ("view", "pure")}
    if not need:
        raise Broken("no function that changes state was found")
    return sorted(need - rows)


def self_test():
    src = 'check(a)\n// check(b)\nlet s = "check(c)"\nenforce(f(x, (y)),\n  "a ) in text")\ncheck(a)\nprecheck(z)\n'
    got = [g[3:] for g in find_guards(src)]
    assert got == [("check(a)", 1), ('enforce(f(x, (y)), "a ) in text")', 1), ("check(a)", 2)], got
    assert without(src, find_guards(src)[1]).count("enforce(true)\n") == 1
    src = 'on api A.f(x)\n  allowing match x { 0 => true\n _ => this == P } checking { check(x) }\n  as k\non api A.g() allowing true as k\n'
    got = [g[3:] for g in find_guards(src)]
    assert got == [("allowing match x { 0 => true _ => this == P }", 1), ("check(x)", 1)], got
    assert without(src, find_guards(src)[0]).startswith("on api A.f(x)\n  allowing this == this checking {")
    src = "api A by rule { }\napi B by anyone { }\napi C by P { f: () -> () }\ncheck(by)\n"
    got = [g[3:] for g in find_guards(src)]
    assert got == [("api C by P", 1), ("check(by)", 1)], got
    assert "api C by anyone { f" in without(src, find_guards(src)[0])
    m = {"contract": "c", "mistake": "b for a", "from": "a", "to": "b"}
    assert with_mistake("x a", m) == "x b"
    for bad in ("x", "a a"):
        try:
            with_mistake(bad, m)
        except Broken:
            continue
        raise AssertionError("a mistake that cannot be made: %r" % bad)
    seen = {"contract": "c", "mistake": "b for a", "caught_by": "tests", "tests": ["behaviour"]}
    assert compare([dict(m, caught_by="tests", tests=["behaviour"])], [seen]) == []
    assert len(compare([dict(m, caught_by="verifier")], [seen])) == 1, "a mistake that something else notices"
    v = {"contract": "c", "guard": "check(a)", "occurrence": 1, "caught_by": "verifier", "category": "x"}
    n = {"contract": "c", "guard": "check(b)", "occurrence": 1, "caught_by": "none"}
    ok = dict(n, reason="redundant", explanation="because")
    assert compare([v, ok], [v, n]) == []
    assert len(compare([ok], [v, n])) == 1, "a guard without an entry"
    assert len(compare([v, ok], [n])) == 1, "an entry without a guard"
    assert len(compare([dict(v, category="y"), ok], [v, n])) == 1, "another category"
    assert len(compare([v, ok], [v, dict(n, caught_by="undecided")])) == 1, "undecided is not `none`"
    assert len(compare([v, dict(ok, explanation=" ")], [v, n])) == 1, "no explanation"
    assert len(compare([v, dict(ok, reason="fine")], [v, n])) == 1, "an unknown reason"
    assert len(compare([v, v, ok], [v, n])) == 1, "two entries for one guard"
    assert stable("(.api101.dom/232[0] <= (UInt.max / 2)) ? v12 : p$/4") == "(.api_.dom[0] <= (UInt.max / 2)) ? v_ : p$"
    f = {"type": "function", "name": "f", "stateMutability": "payable",
         "inputs": [{"type": "tuple", "components": [{"type": "uint256"}, {"type": "bool"}]}]}
    view = dict(f, name="g", stateMutability="view")
    assert missing_rows({"c": [f, view]}, 'row("c", "f((uint256,bool))", x);') == []
    assert missing_rows({"c": [f]}, '// row("c", "f((uint256,bool))", x);') == [("c", "f((uint256,bool))")]
    assert missing_rows({"c": [f]}, 'row("d", "f((uint256,bool))", x);') == [("c", "f((uint256,bool))")]


def find_verumc():
    found = shutil.which("verumc")
    if found:
        return found
    p = subprocess.run(["stack", "exec", "--", "which", "verumc"], cwd=os.path.join(ROOT, "hs"),
                       stdout=subprocess.PIPE, universal_newlines=True)
    if p.returncode:
        raise Broken("verumc not found")
    return p.stdout.strip()


def main(out, work):
    base = os.path.join(out, "foundry")
    if not os.path.isdir(os.path.join(base, "out")):
        raise Broken("no built Foundry project in %s; is forge installed?" % out)
    with open(LEDGER) as f:
        book = json.load(f)
    prefixes, verumc = book["tests"], find_verumc()

    abis = {}
    for c in prefixes:
        with open(os.path.join(out, c, "index", "index.main.abi.json")) as f:
            abis[c] = json.load(f)
    with open(AUTHORITY) as f:
        problems = ["%s: %s: no row in Authority.t.sol" % m for m in missing_rows(abis, f.read())]

    programs = sorted(glob.glob(os.path.join(PLAY, "*", "index.verum")))
    names = [os.path.basename(os.path.dirname(p)) for p in programs]
    if set(names) != set(prefixes):
        raise Broken("guards.json names other contracts than examples/verum has")
    todo, srcs = [], {}
    for c, p in zip(names, programs):
        with open(p) as f:
            srcs[c] = f.read()
        for g in find_guards(srcs[c]):
            todo.append(({"contract": c, "guard": g[3], "occurrence": g[4]}, without(srcs[c], g)))
    if not todo:
        raise Broken("no guards were found")
    for m in book["mistakes"]:
        if m["contract"] not in srcs:
            raise Broken("no contract %s" % m["contract"])
        todo.append(({"contract": m["contract"], "mistake": m["mistake"]}, with_mistake(srcs[m["contract"]], m)))
    jobs = [(verumc, base, prefixes[e["contract"]], e, src, os.path.join(work, "m%02d" % i))
            for i, (e, src) in enumerate(todo)]
    with ThreadPoolExecutor(int(os.environ.get("JOBS", "6"))) as ex:
        observed = list(ex.map(lambda j: observe(*j), jobs))
    for e in observed:
        print("%-9s %s: %s" % (e["caught_by"], e["contract"], key(e)[1]))
    for what, field in (("guards", "guard"), ("mistakes", "mistake")):
        n = Counter(e["caught_by"] for e in observed if field in e)
        print("%s: %s" % (what, ", ".join("%s %d" % kv for kv in sorted(n.items()))))
    return problems + compare(book["guards"] + book["mistakes"], observed)


if __name__ == "__main__":
    args = sys.argv[1:]
    if len(args) > 1 or (args and args[0].startswith("-") and args[0] != "--self-test"):
        sys.exit(__doc__)
    self_test()
    if args == ["--self-test"]:
        print("ok")
        sys.exit(0)
    tmp = tempfile.mkdtemp(prefix="verum-guards-")
    try:
        if args:
            outdir = os.path.abspath(args[0])
        else:
            outdir = os.path.join(tmp, "playground")
            subprocess.run([os.path.join(ROOT, "scripts", "check-verum-playground.sh"), outdir],
                           check=True, stdout=subprocess.DEVNULL)
        found = main(outdir, os.path.join(tmp, "work"))
    except (Broken, subprocess.CalledProcessError) as e:
        sys.exit("check-verum-guards: the check did not work: %s" % e)
    finally:
        shutil.rmtree(tmp, ignore_errors=True)
    if found:
        sys.exit("\n".join(found + ["%d problems" % len(found)]))
    print("the ledger is right, and every function that changes state has an authority row")
