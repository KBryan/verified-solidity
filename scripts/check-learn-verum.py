#!/usr/bin/env python3
"""check-learn-verum: does docs/Learn-Verum.html say what the compiler does?

usage: scripts/check-learn-verum.py [--links] [GUIDE]
       scripts/check-learn-verum.py --self-test

1. Each program that the guide labels "Verified" must compile, with the number
   of theorems that the label gives.
2. Each program that it labels "Refused" must be refused for the reason that
   the guide shows: the category, the line, its text and the claim must be
   those of the compiler's first error, and no Solidity may be emitted. A
   crash, a timeout or an undecided claim is not a refusal.
3. Each file of tests that it labels "Passed" must pass with `verumc --test`,
   with the number of tests that the label gives.
4. There must be at least MINIMUM labelled programs, so that a change to the
   markup cannot hide some.
5. Each #anchor must exist in the page, and each file of this repository that
   the page links to must be in git.

What a program imports comes from the guide, if it has a snippet with that file
name, and otherwise from the directory of the example that its label links to.

  --links      only 4 and 5, which need no compiler
  --self-test  change the guide in ways that must be noticed, and notice them
  GUIDE        another copy of the guide

Programs compile in parallel, 6 at a time (JOBS overrides this), and each may
take TIMEOUT seconds (300). Uses `verumc` from PATH, or from REACHC. Needs `z3`
and `solc`, and `forge` for the tests.
"""

import concurrent.futures
import html.parser
import json
import os
import re
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
GUIDE = ROOT / "docs" / "Learn-Verum.html"
# Raise this when the guide gets more programs. Do not lower it for a pass.
MINIMUM = 90
SITE = "https://kbryan.github.io/verified-solidity/"
REPO = re.compile(r"https://github\.com/KBryan/verified-solidity/(blob|tree)/main/([^#?]+)(#.*)?$")
VOID = {"area", "base", "br", "col", "embed", "hr", "img", "input", "link", "meta", "source", "track", "wbr"}
# Not the reason for a refusal: the name of the file in a message, which is not
# the one used here, and the numbers of the compiler's names.
PLACE = re.compile(r"\S+\.verum(:\d+:\d+)")
MADE_UP = re.compile(r"\bv\d+\b")
# The compiler writes `total/977` for a variable called `total` (a division has
# spaces), and `p$` for the value of a Map.reduce, which the guide calls `sum`.
NUMBERED = re.compile(r"(?<=[\w$])/\d+\b")
REDUCTION = "p$"


class Node:
    def __init__(self, tag, attrs, parent, line):
        self.tag, self.attrs, self.parent, self.line = tag, attrs, parent, line
        self.children = []

    def walk(self):
        yield self
        for c in self.children:
            if isinstance(c, Node):
                yield from c.walk()

    def text(self):
        return "".join(c if isinstance(c, str) else c.text() for c in self.children)

    def classes(self):
        return (self.attrs.get("class") or "").split()

    def find(self, tag, cls=None):
        return [n for n in self.walk() if n.tag == tag and (cls is None or cls in n.classes())]


class Page(html.parser.HTMLParser):
    def __init__(self, source):
        super().__init__(convert_charrefs=True)
        self.root = self.at = Node("", {}, None, 0)
        self.feed(source)
        self.close()

    def handle_starttag(self, tag, attrs):
        n = Node(tag, dict(attrs), self.at, self.getpos()[0])
        self.at.children.append(n)
        if tag not in VOID:
            self.at = n

    def handle_endtag(self, tag):
        n = self.at
        while n.parent and n.tag != tag:
            n = n.parent
        if n.parent:
            self.at = n.parent

    def handle_data(self, data):
        self.at.children.append(data)


class Program:
    """A labelled program. `theorems` is None if the label gives no number;
    `reason` is what the guide shows for a refusal. `tests` is None, or the number
    of tests in a file of tests."""

    def __init__(self, line, text, name, linked, refused, theorems, reason, tests=None):
        self.tests = tests
        self.line, self.text, self.name, self.linked = line, text, name, linked
        self.refused, self.theorems, self.reason = refused, theorems, reason


def squeeze(s):
    return re.sub(r"\s+", " ", s).strip()


def read_label(s):
    """(refused, theorems) for the text of a label, or None."""
    m = re.fullmatch(r"Verified(?:[:.] (\d+) theorems?)?\.?", s)
    if m:
        return False, int(m[1]) if m[1] else None
    return (True, None) if re.fullmatch(r"Refused(\. No Solidity)?\.?", s) else None


def read_out(out):
    """The reason in a div.out, which shows one error."""
    title, at, *rest = out.find("p")
    m = re.fullmatch(r"Line (\d+): (.*)", at.text(), re.S)
    category = title.find("code")
    if "at" not in at.classes() or not m or not category or not rest:
        raise ValueError("cannot read the error on line %d of the guide" % out.line)
    return {"category": category[0].text(), "line": int(m[1]), "excerpt": m[2], "claim": rest[0].text()}


def programs(page):
    """The labelled programs of the page, and what is wrong with the labels."""
    found, bad = [], []
    order = list(page.root.walk())
    place = {id(n): i for i, n in enumerate(order)}

    def reason_for(fig):
        # Chapters and exercises show the error after the program, with at most
        # a heading between. Examples show it before, under the same heading.
        i = place[id(fig)] + len(list(fig.walk()))
        for n in order[i:]:
            if n.tag == "div" and "out" in n.classes():
                return read_out(n)
            if n.tag not in ("details", "summary"):
                break
        for n in reversed(order[: place[id(fig)]]):
            if n.tag == "div" and "out" in n.classes():
                return read_out(n)
            if n.tag in ("h1", "h2", "pre", "figure", "section"):
                break
        return None

    for cap in page.root.find("figcaption"):
        spans = cap.find("span")
        label = read_label(spans[0].text()) if spans else None
        passed = re.fullmatch(r"Passed: (\d+) tests?", spans[0].text()) if spans else None
        if passed:
            label = False, None
        pre = cap.parent.find("pre")
        if not label or len(pre) != 1 or not {"ok", "no"} & set(spans[0].classes()):
            bad.append("line %d: cannot read the label %r" % (cap.line, squeeze(cap.text())))
            continue
        if label[0] != ("no" in spans[0].classes()):
            bad.append("line %d: the colour of the label is not that of %r" % (cap.line, spans[0].text()))
        name = squeeze(spans[1].text()) if len(spans) > 1 else ""
        repo = [REPO.match(a.attrs.get("href") or "") for a in cap.find("a")]
        linked = repo[0][2] if repo and repo[0] else None
        try:
            reason = reason_for(cap.parent) if label[0] else None
        except ValueError as e:
            bad.append(str(e))
            continue
        found.append(Program(cap.line, pre[0].text(), name, linked, *label, reason, int(passed[1]) if passed else None))

    # The programs of the landing page have the result after them, and leave
    # out the line that names the language version.
    for res in page.root.find("div", "res"):
        pre = [n for n in res.parent.children if isinstance(n, Node) and n.tag == "pre"]
        label = read_label(squeeze(res.find("b")[0].text())) if res.find("b") else None
        if not label or len(pre) != 1:
            bad.append("line %d: cannot read the result %r" % (res.line, squeeze(res.text())))
            continue
        reason = None
        if label[0]:
            m = re.search(r"Line (\d+): ", res.text())
            claim = res.find("code")
            if m and claim:
                reason = {"line": int(m[1]), "claim": claim[0].text()}
        found.append(Program(pre[0].line, "verum 0.1\n\n" + pre[0].text(), "", None, *label, reason))
    return found, bad


def links(page):
    """What is wrong with the links of the page."""
    bad = []
    ids = [n.attrs["id"] for n in page.root.walk() if n.attrs.get("id")]
    bad += ["two elements have the id %r" % i for i in sorted({i for i in ids if ids.count(i) > 1})]
    out = subprocess.run(["git", "ls-files", "-z"], cwd=ROOT, capture_output=True, text=True, check=True)
    files = set(out.stdout.split("\0")) - {""}
    dirs = {str(p) for f in files for p in Path(f).parents}
    for n in page.root.walk():
        url = n.attrs.get("href") or ""
        if url.startswith(SITE + "#"):
            url = url[len(SITE):]
        m = REPO.match(url)
        if url.startswith("#"):
            ok = url[1:] in ids
        elif m:
            # An anchor in a file would need a check of its own.
            ok = not m[3] and m[2].rstrip("/") in (files if m[1] == "blob" else dirs)
        else:
            ok = "github.com/KBryan/verified-solidity/blob/" not in url and "/verified-solidity/tree/" not in url
        if not ok:
            bad.append("line %d: the link %s leads nowhere" % (n.line, url))
    return bad


def imports(text):
    return re.findall(r'^import "([^"]+)"', text, re.M)


def write_imports(text, program, snippets, where):
    """Write the files that a program imports, and those that they import."""
    for name in imports(text):
        if "/" in name:
            raise ValueError("cannot supply the import %r" % name)
        if (where / name).exists():
            continue
        beside = (ROOT / program.linked).parent / name if program.linked else None
        if name in snippets:
            found = snippets[name]
        elif beside and beside.is_file():
            found = beside.read_text()
        else:
            raise ValueError("neither the guide nor its example has the import %r" % name)
        (where / name).write_text(found)
        write_imports(found, program, snippets, where)


def same(guide, compiler):
    compiler = NUMBERED.sub("", compiler or "").replace(REDUCTION, "sum")
    guide, compiler = (MADE_UP.sub("v", PLACE.sub(r"FILE\1", squeeze(x))) for x in (guide, compiler))
    return guide == compiler


def compare(reason, error):
    """What differs between the reason in the guide and the first error."""
    source = error["source"] or {}
    claims = [error["message"]]
    if error["obligation"]:
        label = " (%s)" % error["label"] if error["label"] else ""
        claims.append("Must hold: " + error["obligation"] + label)
    bad = []
    if "category" in reason and reason["category"] != error["category"]:
        bad.append("the category is %s, not %s" % (error["category"], reason["category"]))
    if reason["line"] != source.get("line"):
        bad.append("the line is %s, not %d" % (source.get("line"), reason["line"]))
    if "excerpt" in reason and not same(reason["excerpt"], source.get("excerpt")):
        bad.append("the text of the line is %r, not %r" % (source.get("excerpt"), reason["excerpt"]))
    if not any(same(reason["claim"], c) for c in claims):
        bad.append("the claim is %r, not %r" % (squeeze(claims[-1]), squeeze(reason["claim"])))
    return bad


def run_tests(program, snippets):
    """The same as `check`, for a file of tests."""
    with tempfile.TemporaryDirectory(prefix="learn-verum-") as tmp:
        (Path(tmp) / "index.test.verum").write_text(program.text + "\n")
        try:
            write_imports(program.text, program, snippets, Path(tmp))
        except ValueError as e:
            return [str(e)], "not run"
        limit = int(os.environ.get("TIMEOUT", "300"))
        try:
            run = subprocess.run(
                [os.environ.get("REACHC", "verumc"), "--test", "index.test.verum"],
                cwd=tmp, capture_output=True, text=True, timeout=limit,
            )
        except subprocess.TimeoutExpired:
            return ["it took more than %d seconds" % limit], "timeout"
    if run.returncode != 0:
        return ["the tests do not pass: " + (run.stdout + run.stderr)[-900:]], "exit code %d" % run.returncode
    m = re.search(r"^(\d+) of \1 tests? passed", run.stdout, re.M)
    n = int(m[1]) if m else None
    bad = [] if n == program.tests else ["the guide says %d tests, and %s passed" % (program.tests, n)]
    return bad, "%s tests passed" % n


def check(program, snippets):
    """(what is wrong, what happened) when the compiler reads a program."""
    if program.tests is not None:
        return run_tests(program, snippets)
    with tempfile.TemporaryDirectory(prefix="learn-verum-") as tmp:
        where, out = Path(tmp, "src"), Path(tmp, "out")
        where.mkdir()
        (where / "index.verum").write_text(program.text + "\n")
        try:
            write_imports(program.text, program, snippets, where)
        except ValueError as e:
            return [str(e)], "not compiled"
        limit = int(os.environ.get("TIMEOUT", "300"))
        try:
            run = subprocess.run(
                [os.environ.get("REACHC", "verumc"), "--disable-reporting", "--sol"]
                + ["--diagnostics", str(Path(tmp, "d.json")), "--dir-dot-reach", str(Path(tmp, ".reach"))]
                + ["-o", str(out), "index.verum"],
                cwd=where, capture_output=True, text=True, timeout=limit,
            )
        except subprocess.TimeoutExpired:
            return ["it took more than %d seconds" % limit], "timeout"
        try:
            d = json.loads(Path(tmp, "d.json").read_text())
        except (OSError, ValueError):
            return ["the compiler wrote no diagnostics: " + (run.stderr or run.stdout)[-600:]], "crash"
        sol = list(out.glob("*.sol"))

    errors = [e for e in d["diagnostics"] if e["severity"] == "error"]
    bad = []
    if d["outcome"] == "success":
        n = sum(a["theorems"]["proved"] for a in d["apps"])
        got = "verified, %d theorems" % n
        if program.refused:
            bad.append("the guide says that it is refused")
        if run.returncode != 0 or not d["verified"] or errors or not sol:
            bad.append("the outcome is success, but the compiler did not verify it and emit Solidity")
        if program.theorems is not None and n != program.theorems:
            bad.append("the guide says %d theorems" % program.theorems)
    else:
        got = "%s: %s" % (d["outcome"], errors[0]["category"] if errors else "no error")
        if not program.refused:
            bad.append("the guide says that it verifies: " + (errors[0]["message"] if errors else ""))
        if d["outcome"] != "rejected" or run.returncode == 0 or not errors:
            bad.append("this is not a refusal")
        elif program.reason:
            bad += compare(program.reason, errors[0])
        if sol:
            bad.append("it emitted Solidity")
    if program.refused and not program.reason:
        bad.append("the guide gives no reason for the refusal")
    return bad, got


def snippets_of(found):
    return {p.name: p.text + "\n" for p in found if p.name and not p.linked}


def check_page(page):
    """What is wrong with the page, apart from what the programs do."""
    found, bad = programs(page)
    if len(found) < MINIMUM:
        bad.append("found %d labelled programs, and there must be at least %d" % (len(found), MINIMUM))
    return found, bad + links(page)


def self_test():
    source = GUIDE.read_text()
    failed = 0

    def try_(name, old, new, want):
        """Change the guide, and compile only the programs that changed."""
        nonlocal failed
        if old not in source:
            print("FAIL %s: the guide no longer has %r" % (name, old))
            failed += 1
            return
        def keys(found):
            # Tests change when what they import does.
            has = snippets_of(found)
            return [
                (p.text, p.refused, p.theorems, str(p.reason), p.tests, p.tests and str([has.get(i) for i in imports(p.text)]))
                for p in found
            ]

        before = set(keys(programs(Page(source))[0]))
        found, bad = check_page(Page(source.replace(old, new, 1)))
        for p, key in zip(found, keys(found)):
            if key not in before:
                bad += check(p, snippets_of(found))[0]
        ok = any(want in b for b in bad)
        failed += not ok
        print("%s %s: %s" % ("ok  " if ok else "FAIL", name, "; ".join(bad) or "not noticed"))

    ok, no = '<span class="ok">Verified: 5 theorems</span>', '<span class="no">Refused</span>'
    underflow = "<code>arithmetic_underflow</code>"
    try_("another number of theorems", ok, ok.replace("5", "6"), "the guide says 6 theorems")
    try_("a verified program labelled Refused", ok, no, "the guide says that it is refused")
    try_("a refused program labelled Verified", no, '<span class="ok">Verified</span>', "the guide says that it verifies")
    try_("another category", underflow, underflow.replace("under", "over"), "the category is arithmetic_underflow")
    try_("another line", '<p class="at">Line 3:', '<p class="at">Line 4:', "the line is 3")
    try_("another claim", "<code>price &gt;= off</code>", "<code>price &gt; off</code>", "the claim is")
    try_("an import that nobody has", '"lib_shares.verum"</i> (', '"lib_none.verum"</i> (', "has the import")
    try_("a program without its label", ok, "<span>Verified: 5 theorems</span>", "cannot read the label")
    try_("a program in other markup", "<figcaption>" + ok, "<div>" + ok, "labelled programs")
    refund = '<i class="k">transfer</i> mine <i class="k">to</i> <i class="b">this</i>\n          <i class="t">Log</i>.refunded'
    try_("a contract that pays the wrong account", refund, refund.replace("this", "Creator"), "alice gets her pledge back")
    try_("another number of tests", "Passed: 2 tests", "Passed: 3 tests", "the guide says 3 tests")
    try_("an anchor that does not exist", 'href="#book-start"', 'href="#book-strat"', "leads nowhere")
    try_("a file that does not exist", "/hs/grammar/Verum.g4", "/hs/grammar/Verum.g5", "leads nowhere")
    return failed


def main():
    args = sys.argv[1:]
    if args == ["--self-test"]:
        return 1 if self_test() else 0
    only_links = "--links" in args
    args = [a for a in args if a != "--links"]
    if len(args) > 1 or any(a.startswith("-") for a in args):
        print(__doc__, file=sys.stderr)
        return 2
    found, bad = check_page(Page(Path(args[0]).read_text() if args else GUIDE.read_text()))
    for b in bad:
        print("FAIL " + b)
    failed = 0
    if not only_links:
        snippets = snippets_of(found)
        with concurrent.futures.ThreadPoolExecutor(int(os.environ.get("JOBS", "6"))) as pool:
            for p, (wrong, got) in zip(found, pool.map(lambda p: check(p, snippets), found)):
                failed += bool(wrong)
                print("%s line %d: %s%s" % ("FAIL" if wrong else "ok  ", p.line, got, "".join("\n       " + w for w in wrong)))
    refused = sum(p.refused for p in found)
    print("%d programs: %d labelled Verified, %d labelled Refused" % (len(found), len(found) - refused, refused))
    if bad or failed:
        print("%d programs are not as the guide says, and %d other problems" % (failed, len(bad)))
        return 1
    print("the links are right" if only_links else "all are as the guide says, and the links are right")
    return 0


if __name__ == "__main__":
    sys.exit(main())
