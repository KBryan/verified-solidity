#!/bin/sh
# check-verum-grammar.sh: check that hs/grammar/Verum.g4 (the normative
# grammar of Verum) agrees with the compiler's parser on the test corpus:
# every accepted .verum file must parse, and every syntax-level negative
# listed in hs/grammar/verum-syntax-negatives.txt must be rejected.
#
# Needs Python 3 and network access. antlr4-tools runs the ANTLR tool, which
# needs Java 11 or later; if none is installed, antlr4-tools installs a JRE
# under ~/.jre. Versions are pinned here.

set -eu

ANTLR_VERSION=4.13.2
ANTLR_TOOLS_VERSION=0.2.2

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

python3 -m venv "$WORK/venv"
"$WORK/venv/bin/pip" install -q "antlr4-tools==$ANTLR_TOOLS_VERSION" "antlr4-python3-runtime==$ANTLR_VERSION"
"$WORK/venv/bin/antlr4" -v "$ANTLR_VERSION" -Dlanguage=Python3 -Xexact-output-dir -o "$WORK/gen" "$ROOT/hs/grammar/Verum.g4"
"$WORK/venv/bin/python" -I "$ROOT/scripts/check-verum-grammar.py" "$WORK/gen" "$ROOT"
