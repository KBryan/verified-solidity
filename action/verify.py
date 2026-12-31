#!/usr/bin/env python3
"""Prove programs with verumc --sol, and check each report. action.yml runs this.

Reads PROGRAMS, ALLOW_ASSUMPTIONS, VERUM_ONLY and REACHC_VERSION, and appends to
GITHUB_STEP_SUMMARY. Fails unless each program verifies without the cache of
solver answers, and each report meets the policy of "Gate CI on the report" in
docs/Learn-Verum.html, where the only assumptions are those that are allowed.

`verify.py --self-test` checks the policy on reports with one thing wrong.
"""

import copy
import glob
import html
import json
import os
import subprocess
import sys


def problems(report, version, allowed):
    """Why a report does not meet the policy."""
    out = []
    if report.get("vr_verified") is not True:
        out.append("not everything was proved")
    if report.get("vr_verifyArithmetic") is not True:
        out.append("arithmetic was not verified")
    if not report.get("vr_theoremCount", 0) > 0:
        out.append("nothing was proved")
    if report.get("vr_cache", {}).get("enabled") is not False:
        out.append("the cache of solver answers was on")
    if report.get("vr_compiler", {}).get("version") != version:
        out.append("the report is not from verumc " + version)
    if not isinstance(report.get("vr_assumptions"), list):
        out.append("it does not say what was assumed")
    else:
        for a in sorted({name(a) for a in report["vr_assumptions"]} - allowed):
            out.append("an assumption that nobody allowed: " + a)
    return out


def name(assumption):
    return "%s %s" % (assumption["ba_kind"], assumption["ba_callee"])


def lines(text):
    return [x.strip() for x in text.splitlines() if x.strip()]


def escape(s, prop=False):
    """For a workflow command, so that a program cannot write one."""
    s = str(s).replace("%", "%25").replace("\r", "%0D").replace("\n", "%0A")
    return s.replace(":", "%3A").replace(",", "%2C") if prop else s


def error(message, file=None, line=None):
    where = " file=" + escape(file, True) if file else ""
    if file and line:
        where += ",line=%d" % line
    print("::error%s::%s" % (where, escape(message)))


def code(s):
    """Any text, as one line of code in a table."""
    return "<code>%s</code>" % html.escape(" ".join(str(s).split())).replace("|", "&#124;")


def table(head, rows):
    return ["", "| %s |" % " | ".join(head), "|%s" % ("---|" * len(head))] + ["| %s |" % " | ".join(r) for r in rows] + [""]


def compile_program(src, verum_only):
    """The exit status, what the compiler says, and the reports that it wrote."""
    out = os.path.join(os.path.dirname(src), "build")
    base = os.path.join(out, os.path.splitext(os.path.basename(src))[0])
    # So that nothing from an earlier build can count
    pattern = glob.escape(base) + ".*.verify.json"
    diagnostics = base + ".diagnostics.json"
    for f in glob.glob(pattern) + [diagnostics]:
        if os.path.exists(f):
            os.remove(f)
    os.makedirs(out, exist_ok=True)
    args = ["verumc", "--sol", "--no-smt-cache", "--diagnostics", diagnostics, "-o", out]
    if verum_only and src.endswith(".verum"):
        args.append("--verum-only")
    status = subprocess.run(args + ["./" + src if src.startswith("-") else src]).returncode
    try:
        with open(diagnostics) as h:
            said = json.load(h)
    except (OSError, ValueError):
        said = {"outcome": "no diagnostics", "diagnostics": []}
    reports = []
    for f in sorted(glob.glob(pattern)):
        with open(f) as h:
            reports.append((f, json.load(h)))
    return status, said, reports


def check(src, verum_only, version, allowed):
    """Whether the program meets the policy, and what the summary says of it."""
    print("::group::" + escape(src), flush=True)
    status, said, reports = compile_program(src, verum_only)
    print("::endgroup::", flush=True)
    bad, text = [], ["### " + code(src), ""]
    if status or said["outcome"] != "success":
        bad.append("the compiler says: " + said["outcome"])
        for d in said["diagnostics"]:
            if d["severity"] == "error":
                at = d.get("source") or {}
                error(d["message"], at.get("file"), at.get("line"))
                bad.append("line %s: %s" % (at.get("line", "?"), d["message"]))
    elif not reports:
        bad.append("there is no report")
    else:
        for f, r in reports:
            bad += ["%s: %s" % (os.path.basename(f), p) for p in problems(r, version, allowed)]
    if bad:
        error("%s: %s" % (src, bad[0]), src)
        return False, text + ["❌ **Refused**", ""] + ["- " + code(b) for b in bad] + [""] + assumptions(reports)
    proved = sum(r["vr_succeeded"] for _, r in reports)
    return True, text + ["✅ %d claims proved by verumc %s" % (proved, version), ""] + assumptions(reports) + stuck(reports)


def assumptions(reports):
    found = [a for _, r in reports for a in r.get("vr_assumptions") or []]
    if not found:
        return ["Nothing in `vr_assumptions`." if reports else "", ""]
    return ["**The proof relies on these. Review each one:**"] + table(
        ["Name for `allow-assumptions`", "Assumed", "Where"],
        [[code(name(a)), code(a["ba_assumed"]), code(a["ba_at"])] for a in found],
    )


def stuck(reports):
    found = [s for _, r in reports for s in r.get("vr_stuckFunds") or []]
    if not found:
        return []
    return ["**Money can get stuck** (a warning, and not a proof):", ""] + [
        "- %s, %s" % (code(s["sf_currency"]), "if %s never acts" % code(s["sf_needs"]) if s["sf_needs"] else "as no step pays it out")
        for s in found
    ] + [""]


LIMITS = """Proved means that specific claims hold for the program. It does not cover front-running, block time, \
recipients that refuse a payment, whether money can ever leave, or **whether the right accounts are allowed to act**. \
Tests and a review are still needed. Do not hold real assets on mainnet with this yet. \
See [what Verum guarantees](https://github.com/KBryan/verified-solidity/blob/main/docs/src/guide/verum-guarantees/index.md).
"""


def main():
    version = os.environ["REACHC_VERSION"]
    allowed = {" ".join(x.split()) for x in lines(os.environ.get("ALLOW_ASSUMPTIONS", ""))}
    verum_only = {"true": True, "false": False}.get(os.environ.get("VERUM_ONLY", "true"))
    if verum_only is None:
        error("verum-only must be true or false")
        return 1
    programs, ok = [], True
    for pattern in lines(os.environ["PROGRAMS"]):
        found = sorted(f for f in glob.glob(pattern, recursive=True) if os.path.isfile(f))
        if not found:
            error("no program matches " + pattern)
            ok = False
        programs += [f for f in found if f not in programs]
    if not programs:
        error("there is no program to verify")
        return 1
    text = ["## Verum", ""]
    for src in programs:
        good, about = check(src, verum_only, version, allowed)
        ok = ok and good
        text += about
    with open(os.environ["GITHUB_STEP_SUMMARY"], "a") as h:
        h.write("\n".join(text + [LIMITS]))
    return 0 if ok else 1


def self_test():
    good = {
        "vr_verified": True, "vr_verifyArithmetic": True, "vr_theoremCount": 3,
        "vr_cache": {"enabled": False}, "vr_compiler": {"version": "1.2.3"},
        "vr_assumptions": [{"ba_kind": "evmRead", "ba_callee": "0x100", "ba_assumed": "havoc: UInt", "ba_at": "x"}],
    }
    allowed = {"evmRead 0x100"}
    assert problems(good, "1.2.3", allowed) == []
    wrong = [
        ("vr_verified", False), ("vr_verified", "true"), ("vr_verifyArithmetic", False), ("vr_theoremCount", 0),
        ("vr_cache", {"enabled": True}), ("vr_cache", {}), ("vr_compiler", {"version": "1.2.4"}), ("vr_assumptions", None),
        ("vr_assumptions", good["vr_assumptions"] + [{"ba_kind": "remote", "ba_callee": "f"}]),
    ]
    for key, value in wrong:
        for change in (lambda r: r.update({key: value}), lambda r: r.pop(key)):
            r = copy.deepcopy(good)
            change(r)
            assert len(problems(r, "1.2.3", allowed)) == 1, (key, value)
    assert len(problems(good, "1.2.3", set())) == 1
    assert len(problems({}, "1.2.3", allowed)) == 6
    assert "\n" not in escape("a\n::error::b") and "|" not in code("a|b\nc") and "<b>" not in code("<b>")
    print("ok")


if __name__ == "__main__":
    sys.exit(self_test() if sys.argv[1:] == ["--self-test"] else main())
