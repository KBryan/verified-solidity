"""Parse the .verum corpus with the parser ANTLR generated from Verum.g4.

usage: check-verum-grammar.py GENERATED_DIR REPO_ROOT

The token stream goes through the layout rule documented in Verum.g4 (and
implemented by Reach.Verum.Lexer.layout) before parsing.
"""

import glob
import os
import sys

gen, root = sys.argv[1], sys.argv[2]
sys.path.insert(0, gen)

from antlr4 import InputStream, CommonTokenStream, Token  # noqa: E402
from antlr4.ListTokenSource import ListTokenSource  # noqa: E402
from antlr4.error.ErrorListener import ErrorListener  # noqa: E402
from VerumLexer import VerumLexer  # noqa: E402
from VerumParser import VerumParser  # noqa: E402

CONT_END = {
    "(", "[", "{", ",", "=", "=>", "->", "|>", "+", "-", "*", "/", "%",
    "==", "!=", "<", "<=", ">", ">=", ":", "|", ".", "..",
    "and", "or", "not", "else",
}
CONT_START = {
    "|>", ".", ")", "]", "{", "|", "else", "and", "or", "publishes",
    "allowing", "checking", "paying", "within", "invariant", "while", "as", "when",
    "then",
}


class Errors(ErrorListener):
    def __init__(self):
        self.errors = []

    def syntaxError(self, recognizer, offending, line, column, msg, e):
        self.errors.append(f"{line}:{column}: {msg}")


def layout(toks):
    out, stack, prev = [], [], None
    for i, t in enumerate(toks):
        if t.type == VerumLexer.NL:
            if stack and stack[-1] != "{":
                continue
            if prev is None or prev == "\n" or prev in CONT_END:
                continue
            nxt = next((u for u in toks[i + 1:] if u.type != VerumLexer.NL), None)
            if nxt is not None and nxt.type != VerumLexer.STRING and nxt.text in CONT_START:
                continue
            out.append(t)
            prev = "\n"
            continue
        if t.text in ("(", "[", "{"):
            stack.append(t.text)
        elif t.text in (")", "]", "}"):
            stack = stack[:-1]
        out.append(t)
        # A string literal never matches a symbol or keyword, and a word
        # after `.` is a member name (`xs.reduce`), even a keyword.
        if t.type == VerumLexer.STRING:
            prev = "<string>"
        elif prev == "." and (t.text[:1].isalpha() or t.text[:1] == "_"):
            prev = "<member>"
        else:
            prev = t.text
    return out


def parses(path):
    # newline="": text mode would turn a lone carriage return into a newline.
    with open(path, encoding="utf-8", newline="") as f:
        src = f.read()
    errs = Errors()
    lexer = VerumLexer(InputStream(src))
    lexer.removeErrorListeners()
    lexer.addErrorListener(errs)
    toks = [t for t in lexer.getAllTokens() if t.channel == Token.DEFAULT_CHANNEL]
    parser = VerumParser(CommonTokenStream(ListTokenSource(layout(toks))))
    parser.removeErrorListeners()
    parser.addErrorListener(errs)
    parser.module_()
    return errs.errors


def main():
    accept = sorted(glob.glob(os.path.join(root, "hs/t/y/*.verum")))
    accept += sorted(glob.glob(os.path.join(root, "examples/*-verum/*.verum")))
    # The playground's rejected variants are refused after parsing.
    accept += sorted(glob.glob(os.path.join(root, "examples/verum/*/*.verum")))
    with open(os.path.join(root, "hs/grammar/verum-syntax-negatives.txt")) as f:
        names = [ln.strip() for ln in f if ln.strip() and not ln.startswith("#")]
    reject = [os.path.join(root, "hs/t/n", n) for n in names]
    bad = 0
    for p in accept:
        errs = parses(p)
        if errs:
            bad += 1
            print(f"FAIL (should parse) {os.path.relpath(p, root)}: {errs[0]}")
    for p in reject:
        if not os.path.exists(p):
            bad += 1
            print(f"FAIL (missing) {os.path.relpath(p, root)}")
        elif not parses(p):
            bad += 1
            print(f"FAIL (should be rejected) {os.path.relpath(p, root)}")
    print(f"{len(accept)} accepted files, {len(reject)} syntax negatives, {bad} mismatches")
    sys.exit(1 if bad else 0)


main()
