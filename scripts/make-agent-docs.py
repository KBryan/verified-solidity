#!/usr/bin/env python3
"""make-agent-docs: write what an AI agent reads about Verum, from the docs.

usage: scripts/make-agent-docs.py            write the files
       scripts/make-agent-docs.py --check    fail if they are not up to date

  agent-skills/verum/context.md  the reference, the error index and three examples
  docs/llms.txt            an index of the documentation, https://llmstxt.org

static.yml publishes both on the website. Never edit them: change the source.
"""

import difflib
import html
import importlib.util
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BLOB = "https://github.com/KBryan/verified-solidity/blob/main/"
RAW = "https://raw.githubusercontent.com/KBryan/verified-solidity/main/"
SITE = "https://kbryan.github.io/verified-solidity/"
CONTEXT, LLMS = "agent-skills/verum/context.md", "docs/llms.txt"
MAX_BYTES = 40000

EXAMPLES = [
    ("examples/verum/08-escrow/index.verum", "Two steps, a secret made public, and a deadline"),
    ("examples/verum/merchant-treasury/index.verum", "An endless `reduce`: anyone pays in, and one account takes out"),
    ("examples/verum/14-pull-auction/index.verum", "A `Map`, a view, a deadline, and payments that nobody can block"),
]
NOT_COVERED = """**Verified does not mean safe.** The compiler proves the claims of the program, and arithmetic, balances and invariants.
It does not cover front-running, block time, recipients that refuse a payment, whether money can ever leave, or whether the right accounts may act.
Every contract still needs tests and a review. Do not hold real assets on mainnet with this yet."""

_spec = importlib.util.spec_from_file_location("learn", os.path.join(ROOT, "scripts", "check-learn-verum.py"))
learn = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(learn)


def read(path):
    with open(os.path.join(ROOT, path), encoding="utf-8") as f:
        return f.read()


def anchors():
    """Each {#anchor} of the docs: its file, and the text of its heading."""
    out = {}
    for d, _, files in sorted(os.walk(os.path.join(ROOT, "docs", "src"))):
        for f in files:
            if f.endswith(".md"):
                path = os.path.relpath(os.path.join(d, f), ROOT)
                for m in re.finditer(r"(?m)^#+ \{#([\w-]+)\} (.*)$", read(path)):
                    out[m[1]] = (path, m[2])
    return out


def page(path, known):
    """A page of the docs as plain Markdown, one level down, without its title."""
    s = re.sub(r"^# .*\n", "", read(path), count=1)
    here = set(re.findall(r"\{#([\w-]+)\}", s))

    def target(name):
        if name not in known:
            sys.exit("%s links to %s, which no heading has" % (path, name))
        return known[name]

    def link(m):
        return m[1] if m[2] in here or target(m[2])[0] == path else "[%s](%s%s)" % (m[1], BLOB, target(m[2])[0])

    def seclink(m):
        if re.fullmatch(r"R[A-Z]+\d{4}", m[1]):
            return "[%s](%sdocs/src/rsh/errors/index.md)" % (m[1], BLOB)
        where, title = target(m[1])
        return "[%s](%s%s)" % (title, BLOB, where)

    s = re.sub(r"\[([^\]]*)\]\(##([\w-]+)\)", link, s)
    s = re.sub(r'@\{seclink\("([\w-]+)"\)\}', seclink, s)
    s = s.replace("@{REPO}", BLOB[: -len("/blob/main/")])
    s = re.sub(r"`\{![\w]+\} ", "`", s)
    s = re.sub(r"(?m)^(#+) \{#[\w-]+\} ", r"\1 ", s)
    left = re.search(r"@\{|\(##|\{#|\{!", s)
    if left:
        sys.exit("%s has markup that this script does not know: %s" % (path, s[left.start():][:60]))
    return s.strip()


def cell(node):
    """The text of a cell, with its code marked as such."""
    if isinstance(node, str):
        return node
    inner = "".join(cell(c) for c in node.children)
    return "`%s`" % inner if node.tag == "code" else inner


def errors():
    """The two tables of the guide's error index."""
    out = []
    section = next(n for n in learn.Page(read("docs/Learn-Verum.html")).root.walk() if n.attrs.get("id") == "errors")
    tables = section.find("table")
    if len(tables) != 2:
        sys.exit("the error index has %d tables, and not 2" % len(tables))
    for title, t in zip(("Proofs that fail", "Other codes"), tables):
        rows = [[" ".join(cell(c).replace("|", "\\|").split()) for c in r.children if not isinstance(c, str)] for r in t.find("tr")]
        if len(rows) < 5:
            sys.exit("the table %s has only %d rows" % (title, len(rows)))
        out += ["### " + title, "", "| %s |" % " | ".join(rows[0]), "|" + "---|" * len(rows[0])]
        out += ["| %s |" % " | ".join(r) for r in rows[1:]] + [""]
    return "\n".join(out)


def context():
    known = anchors()
    parts = [
        "<!-- Made by scripts/make-agent-docs.py from the documentation. Do not edit. -->",
        "# Verum, for an AI agent",
        "Verum (`.verum`) is a small functional language for smart contracts. "
        "Its compiler, `verumc --sol`, writes Solidity only if it proves every claim of the program.",
        NOT_COVERED,
        "# How to work", page("docs/src/guide/verum-agents/index.md", known),
        "# Reference", page("docs/src/guide/verum-reference/index.md", known),
        "# Error index", errors().strip(),
        "A program with a syntax or type error gives a message that says what to write instead. "
        "[The website](%s#errors-messages) lists them." % SITE,
        "# Examples", "Each one verifies, and is tested in the repository.",
    ]
    for path, about in EXAMPLES:
        parts += ["## " + about, "[`%s`](%s%s)" % (path, BLOB, path), "```verum\n%s\n```" % read(path).strip()]
    s = "\n\n".join(parts) + "\n"
    if len(s.encode()) > MAX_BYTES:
        sys.exit("%s would have %d bytes, and it must be compact: at most %d" % (CONTEXT, len(s.encode()), MAX_BYTES))
    return s


def llms():
    def item(name, url, about):
        return "- [%s](%s): %s" % (name, url, about)

    doc = lambda p: RAW + "docs/src/guide/%s/index.md" % p
    for p in ("verum", "verum-guarantees", "compiler-diagnostics", "verified-solidity", "verified-solidity-programming"):
        read("docs/src/guide/%s/index.md" % p)
    return "\n".join([
        "# Verum", "",
        "> A small functional language for smart contracts. Its compiler writes Solidity only after Z3 proves a fixed set of properties and the claims of the program.", "",
        NOT_COVERED, "",
        "To write Verum, read the first file: it has the reference, the error index and three examples.", "",
        "## Start here", "",
        item("Verum for an AI agent", SITE + "verum-context.md", "all that is needed to write a contract, in one file"),
        item("Skill for an agent", RAW + "agent-skills/verum/SKILL.md", "write, compile, repair, test, and what to report to a person"),
        item("What Verum guarantees", doc("verum-guarantees"), "what is proved, what is only checked, and what is neither"),
        item("Install", RAW + "README.md", "the compiler, for Linux on x86-64 and macOS on Apple silicon"), "",
        "## More", "",
        item("The Verum guide", doc("verum"), "the language, explained"),
        item("JSON diagnostics", doc("compiler-diagnostics"), "the fields and categories of `--diagnostics`"),
        item("Verified Solidity output", doc("verified-solidity"), "the emitted files, the ABI and the fields of `verify.json`"),
        item("Programming guide", doc("verified-solidity-programming"), "patterns, tests, and a checklist before deployment"),
        item("Examples", BLOB.replace("/blob/", "/tree/") + "examples/verum", "fourteen contracts, each with a variant that is refused"), "",
        "## Optional", "",
        item("Learn Verum", SITE, "the same as a book for people"),
        item("What is known about mainnet", RAW + "research/verum/mainnet/README.md", "what was checked, and what stands in the way"),
        item("Changelog", RAW + "docs/src/changelog/index.md", "among other things, false claims that earlier versions accepted"), ""])


def main():
    stale = 0
    for path, new in ((CONTEXT, context()), (LLMS, llms())):
        full = os.path.join(ROOT, path)
        old = read(path) if os.path.exists(full) else ""
        if sys.argv[1:] == ["--check"]:
            if old != new:
                stale += 1
                sys.stdout.writelines(list(difflib.unified_diff(old.splitlines(True), new.splitlines(True), path, "from the docs"))[:40])
        else:
            with open(full, "w", encoding="utf-8") as f:
                f.write(new)
            print("%s: %d bytes" % (path, len(new.encode())))
    if stale:
        sys.exit("run scripts/make-agent-docs.py, and commit the result")


if __name__ == "__main__":
    main()
