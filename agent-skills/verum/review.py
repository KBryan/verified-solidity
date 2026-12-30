#!/usr/bin/env python3
"""List what a person has to review in a Verum program.

usage: review.py PROGRAM.verum [--report VERIFY.json] [--since OLDER.verum]
       review.py --self-test

Prints who may act, who is paid, what the proof assumes, and which claims of an
older version are gone. Exits with 1 if any is gone, so that nobody misses it.

It reads the text of one file. It proves nothing, does not follow imports, and
cannot tell whether an account is the right one or a new claim is weaker.
"""

import argparse
import contextlib
import io
import json
import re
import sys
from collections import Counter

CLAUSE = r"\s(?:allowing|checking|paying|within|as|when|publishes|else)\b"


def blank(src):
    """The program with comments and strings as spaces, at the same offsets."""
    pat = r'"(?:\\.|[^"\\\n])*"|//[^\n]*|/\*.*?\*/'
    return re.sub(pat, lambda m: re.sub(r"[^\n]", " ", m.group()), src, flags=re.S)


def uncomment(src):
    return re.sub(r'("(?:\\.|[^"\\\n])*")|//[^\n]*|/\*.*?\*/', lambda m: m.group(1) or " ", src, flags=re.S)


def close(code, i):
    """The offset after the bracket that closes the one before `i`."""
    depth = 1
    while depth and i < len(code):
        depth += {"(": 1, "{": 1, "[": 1, ")": -1, "}": -1, "]": -1}.get(code[i], 0)
        i += 1
    return i


def until(code, i, stop):
    """The offset of the first match of `stop` that is outside of brackets."""
    while i < len(code):
        if code[i] in "({[":
            i = close(code, i + 1)
            continue
        if code[i] in ")}]" or re.compile(stop).match(code, i):
            return i
        i += 1
    return i


def text(src, a, b):
    return " ".join(uncomment(src[a:b]).split())


def line(src, i):
    return src.count("\n", 0, i) + 1


def actors(src):
    """(line, what, who) for each step that somebody takes."""
    code, out, who = blank(src), [], {}
    for m in re.finditer(r"(?<![\w.])api\s+(\w+)\s+by\s+(\w+)", code):
        who[m[1]] = m[2]
    for m in re.finditer(r"(?<![\w.])(?:call|on\s+api)\s+(\w+)\.(\w+)\s*\(", code):
        by, i = who.get(m[1], "unknown: its api is not in this file"), close(code, m.end())
        rule = re.compile(r"\s*allowing\b").match(code, i)
        if by == "rule":
            by = "whoever meets: " + text(src, rule.end(), until(code, rule.end(), CLAUSE)) if rule else "unknown: no rule was found"
            by = "**anyone** (`allowing true`)" if by == "whoever meets: true" else by
        elif by == "anyone":
            by = "**anyone**"
        out.append((line(src, m.start()), "call `%s.%s`" % (m[1], m[2]), by))
    for m in re.finditer(r"(?<![\w.])(?:on\s+)?(\w+)\s+(?:\{|(publishes|pays)\b)", code):
        if m[2] or m[0].startswith("on"):
            out.append((line(src, m.start()), "publish or pay", "participant " + m[1]))
    return sorted(set(out))


def payments(src):
    """(line, amount, to whom) for each payment."""
    code, out = blank(src), []
    for m in re.finditer(r"(?<![\w.])transfer\s", code):
        to = until(code, m.end(), r"\sto\s")
        end = until(code, to + 3, r"[\n;]")
        out.append((line(src, m.start()), text(src, m.end(), to), text(src, to + 3, end)))
    for m in re.finditer(r"(?<![\w.])closeTo\s*\(", code):
        out.append((line(src, m.start()), "everything that is left", text(src, m.end(), until(code, m.end(), ","))))
    return sorted(out)


def claims(src):
    """Each claim and rule, without its message, and how often it occurs."""
    code, out = blank(src), Counter()

    def add(a, b):
        s = re.sub(r',\s*"(?:\\.|[^"\\\n])*"\s*(?=\)?$)', "", text(src, a, b))
        out[re.sub(r"\s+", " ", s).strip()] += 1

    for m in re.finditer(r"(?<![\w.])(assert|check|enforce|unknowable)\s*\(", code):
        add(m.start(), close(code, m.end()))
    for m in re.finditer(r"(?<![\w.])invariant\b", code):
        add(m.start(), until(code, m.end(), r"\s(?:invariant|while)\b"))
    for m in re.finditer(r"(?<![\w.])allowing\b", code):
        add(m.start(), until(code, m.end(), CLAUSE))
    for m in re.finditer(r"(?<![\w.])within\b", code):
        add(m.start(), until(code, m.end(), r"\n"))
    for m in re.finditer(r"(?<![\w.])api\s+\w+\s+by\s+\w+", code):
        add(m.start(), m.end())
    for m in re.finditer(r"\{\s*\w+\s*:[^{}|]*\|[^{}]*\}", code):
        add(m.start(), m.end())
    return out


def section(title, head, rows, none):
    print("\n## %s\n" % title)
    if not rows:
        print(none)
        return
    print("| %s |\n|%s" % (" | ".join(head), "---|" * len(head)))
    for r in rows:
        print("| %s |" % " | ".join(str(x).replace("|", "\\|") for x in r))


def review(src, report=None, older=None):
    """Prints the review. Returns how many claims are gone."""
    print("# For a person to review\n\nTaken from the text of the program. Nothing here is proved.")
    imports = re.findall(r"(?m)^\s*import\b.*$", uncomment(src))
    if imports:
        print("\n**This file imports others, which are not covered here:** `%s`" % "`, `".join(x.strip() for x in imports))
    section("Who may act", ["Line", "What", "Who"], actors(src), "No step was found.")
    first = next((w for _, what, w in actors(src) if what == "publish or pay"), None)
    if first:
        print("\nWhoever deploys the contract becomes the %s for good." % first)
    section("Who is paid", ["Line", "Amount", "To"], [(n, "`%s`" % a, "`%s`" % b) for n, a, b in payments(src)], "No payment was found.")
    if report is not None:
        print("\n## The report\n\n%s by %s %s, %d claims." % (
            "Verified" if report["vr_verified"] else "**NOT VERIFIED**",
            report["vr_compiler"]["name"], report["vr_compiler"]["version"], report["vr_succeeded"]))
        section("What the proof assumes", ["Kind", "What", "Assumed", "Where"],
                [(a["ba_kind"], a["ba_callee"], a["ba_assumed"], a["ba_at"])
                 for a in report["vr_assumptions"] + (report.get("vr_networkAssumptions") or [])],
                "Nothing is listed.")
        print("\nIt also trusts the compiler, Z3 and `solc`, and that a hash reveals nothing.")
        section("Where money can get stuck", ["Currency", "Without whom"],
                [(s["sf_currency"], s["sf_needs"] or "no step pays it out") for s in report.get("vr_stuckFunds") or []],
                "The compiler gave no warning, which does not mean that money can always leave.")
    else:
        print("\n**No report was given, so the assumptions of the proof are not listed.**")
    gone = Counter()
    if older is not None:
        gone = claims(older) - claims(src)
        section("Claims and rules that are gone or changed", ["Before"], [("`%s`" % c,) for c in sorted(gone.elements())],
                "None. Each is still there, word for word.")
        if gone:
            print("\nA claim is listed if its text changed at all, so also after a rename. Explain each one.")
    else:
        print("\n**No older version was given, so nobody checked whether a claim was removed.**")
    return sum(gone.values())


def self_test():
    src = '''verum 0.1
// api Fake by anyone
protocol main {
  participant Owner { }
  api A by Owner { f: (UInt) -> () }
  api B by rule { g: () -> (), h: () -> () }
  Owner publishes () {
    reduce (n = 0)
      invariant balance() == n, "a, b"
      while true {
        on api A.f(x) checking { check(x <= n, "to no-one") } as k {
          transfer x to (if n > 1 { Owner } else { this })
          k(())
          next n - x
        }
        on api B.g() allowing this == Owner or (n == 1) as k { k(()); next n }
        on api B.h() allowing true as k { k(()); next n }
      }
  }
}
'''
    assert [(a, b) for _, a, b in actors(src)] == [
        ("publish or pay", "participant Owner"), ("call `A.f`", "Owner"),
        ("call `B.g`", "whoever meets: this == Owner or (n == 1)"), ("call `B.h`", "**anyone** (`allowing true`)")], actors(src)
    assert payments(src) == [(12, "x", "(if n > 1 { Owner } else { this })")], payments(src)
    for old, new, lost in [
        ("x <= n,", "x <= n + 1,", "check(x <= n)"),
        ("balance() == n,", "true,", "invariant balance() == n"),
        ("allowing this == Owner or (n == 1)", "allowing true", "allowing this == Owner or (n == 1)"),
        ("api A by Owner", "api A by anyone", "api A by Owner"),
        ('checking { check(x <= n, "to no-one") }', "", "check(x <= n)"),
    ]:
        assert src.count(old) == 1, old
        assert list(claims(src) - claims(src.replace(old, new))) == [lost], (old, claims(src))
    assert not claims(src) - claims(src.replace('"a, b"', '"other"').replace("// api", "// "))
    out = io.StringIO()
    entry = {"ba_kind": "k", "ba_callee": "c", "ba_at": "a"}
    report = {"vr_verified": True, "vr_compiler": {"name": "reachc", "version": "1"}, "vr_succeeded": 3, "vr_stuckFunds": [],
              "vr_assumptions": [dict(entry, ba_assumed="of a token")], "vr_networkAssumptions": [dict(entry, ba_assumed="of ether")]}
    with contextlib.redirect_stdout(out):
        assert review(src, report, src) == 0 and review(src.replace("x <= n,", "true,"), report, src) == 1
    for said in "of a token", "of ether", "deploys the contract becomes the participant Owner":
        assert said in out.getvalue(), said
    print("ok")


def main():
    p = argparse.ArgumentParser(description="List what a person has to review in a Verum program.")
    p.add_argument("program", nargs="?")
    p.add_argument("--report")
    p.add_argument("--since")
    p.add_argument("--self-test", action="store_true")
    a = p.parse_args()
    if a.self_test:
        return self_test()
    if not a.program:
        p.error("which program?")

    def read(path):
        with open(path, encoding="utf-8") as f:
            return f.read()

    return 1 if review(read(a.program), json.loads(read(a.report)) if a.report else None, read(a.since) if a.since else None) else 0


if __name__ == "__main__":
    sys.exit(main())
