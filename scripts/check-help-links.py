#!/usr/bin/env python3
"""check-help-links: the documentation that the compiler links to exists.

usage: scripts/check-help-links.py

Every error code in hs/src has a section in docs/src/rsh/errors/index.md, and
every link into this repository's docs, in the sources of the compiler, the
CLI and the editor, and in the outputs that tests compare, leads to a section.
GitHub shows those pages, so the anchors are the ones that it makes. Needs no
build and no network.
"""

import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
BLOB = "https://github.com/KBryan/verified-solidity/blob/main/"
ERRORS = "docs/src/rsh/errors/index.md"
# Thrown only as `impossible`, so no user sees its link.
INTERNAL = {"RX0001"}


def git_files(*args):
    out = subprocess.run(["git", "grep", "-lI", *args], cwd=ROOT, capture_output=True, text=True)
    if out.returncode > 1:
        sys.exit(out.stderr)
    return out.stdout.split("\n")[:-1]


def anchors(page):
    """The anchors that GitHub gives the headings of a page."""
    found = set()
    fence = False
    for line in (ROOT / page).read_text().split("\n"):
        if line.startswith("```"):
            fence = not fence
        m = None if fence else re.match(r"#{1,6} +(.*)", line)
        if m:
            slug = re.sub(r"[^\w\- ]", "", m[1].strip().lower()).replace(" ", "-")
            n, name = 0, slug
            while name in found:
                n += 1
                name = f"{slug}-{n}"
            found.add(name)
    return found


def error_codes():
    """Every code of every HasErrorCode instance."""
    codes = {}
    for f in git_files("errPrefix = const", "--", "hs/src"):
        for inst in re.split(r"\n(?=\S)", (ROOT / f).read_text()):
            prefix = re.search(r'errPrefix = const "(\w+)"', inst)
            if not prefix:
                continue
            index = inst[inst.index("errIndex") :]
            numbers = re.findall(r"->\s*(\d+)\b", index) or re.findall(r"errIndex .*?=(?: const)? (\d+)", index)
            if not numbers:
                sys.exit(f"{f}: cannot read the codes of {prefix[1]}")
            for n in numbers:
                codes[f"{prefix[1]}{int(n):04d}"] = f
    return codes


def main():
    bad = []
    pages = {ERRORS: anchors(ERRORS)}
    codes = error_codes()
    for code, f in sorted(codes.items()):
        c = code.lower()
        if code not in INTERNAL and f"{c}-{c}" not in pages[ERRORS]:
            bad.append(f"{code} ({f}) has no section in {ERRORS}")

    # A link that ends in `#` is a prefix, to which the source adds a code.
    links = 0
    where = ["--", "hs/src", "hs/app", "hs/t", "vsce/server/src", "vsce/client/src", "examples"]
    for f in git_files("-F", BLOB + "docs/", *where):
        for page, anchor in re.findall(re.escape(BLOB) + r"(docs/[\w./-]+\.md)(?:#([\w-]*))?", (ROOT / f).read_text()):
            links += 1
            if not (ROOT / page).is_file():
                bad.append(f"{f}: no page {page}")
            elif anchor and anchor not in pages.setdefault(page, anchors(page)):
                bad.append(f"{f}: no section #{anchor} in {page}")

    for f in git_files("-F", "docs.reach.sh/rsh/errors", *where[:-1], "examples/*.txt"):
        bad.append(f"{f}: links to the errors of the original Reach")

    if not links:
        bad.append("found no links")
    print("\n".join(bad) or f"{len(codes)} codes and {links} links lead to a section")
    sys.exit(bool(bad))


if __name__ == "__main__":
    main()
