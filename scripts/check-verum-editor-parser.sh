#!/bin/sh
# check-verum-editor-parser.sh: check the VS Code extension's editor parser
# for Verum (vsce/server/src/verum):
#   1. the TypeScript parser in vsce/server/src/verum/gen is what ANTLR
#      generates from hs/grammar/Verum.g4 (with --accept, regenerate it);
#   2. the extension builds (the webpack bundle and tsc);
#   3. the editor parser agrees with the compiler's parser on the .verum
#      corpus, as scripts/check-verum-grammar.sh checks the Python one, and
#      no edited version of the corpus makes it throw;
#   4. the syntax highlighting (vsce/syntaxes/verum.tmLanguage.json) is
#      contributed, covers the grammar's keywords, and agrees with the editor
#      parser on which contextual words are keywords
#      (vsce/scripts/check-verum-highlighting.js);
#   5. code completion (vsce/server/src/verum/completion.ts) offers what its
#      cases expect, and no cursor position in the corpus makes it throw
#      (vsce/server/src/verum/checkCompletion.ts);
#   6. hover (vsce/server/src/verum/hover.ts) says what its cases expect, and
#      no word in the corpus makes it throw (vsce/server/src/verum/checkHover.ts);
#   7. go to definition (vsce/server/src/verum/definition.ts) goes where its
#      cases expect, and from every word in the corpus to a declaration of
#      the same name or nowhere (vsce/server/src/verum/checkDefinition.ts);
#   8. find references (vsce/server/src/verum/references.ts) finds what its
#      cases expect, and the same set from every reference in the corpus
#      (vsce/server/src/verum/checkReferences.ts);
#   9. rename (vsce/server/src/verum/rename.ts) edits or refuses as its cases
#      expect, and renames the names in the corpus and back
#      (vsce/server/src/verum/checkRename.ts);
#  10. the outline (vsce/server/src/verum/outline.ts) is what its cases
#      expect, and has the declarations in the corpus
#      (vsce/server/src/verum/checkOutline.ts);
#  11. signature help (vsce/server/src/verum/signature.ts) shows what its
#      cases expect, and a signature that fits every call in the corpus to a
#      function its file declares (vsce/server/src/verum/checkSignature.ts);
#  12. semantic highlighting (vsce/server/src/verum/tokens.ts) gives names the
#      types its cases expect, and in the corpus the type of their
#      declaration (vsce/server/src/verum/checkTokens.ts);
#  13. code folding (vsce/server/src/verum/folding.ts) folds the lines its
#      cases expect, and every block in the corpus
#      (vsce/server/src/verum/checkFolding.ts);
#  14. the formatter (vsce/server/src/verum/format.ts) formats its cases as
#      expected, changes only whitespace in the corpus, and leaves the
#      programs in examples/ as they are (vsce/server/src/verum/checkFormat.ts);
#  15. the code actions (vsce/server/src/verum/actions.ts) are those its
#      cases expect, none is offered in the accepted programs, and the fixes
#      undo JavaScript spellings of them (vsce/server/src/verum/checkActions.ts);
#  16. the inlay hints (vsce/server/src/verum/hints.ts) are those its cases
#      expect, and in the corpus each is at a name or a literal
#      (vsce/server/src/verum/checkHints.ts).
#
# Needs Python 3, Node.js and network access; Java 11 or later as for
# check-verum-grammar.sh. The ANTLR version must match the antlr4 runtime
# pinned in vsce/server/package.json.

set -eu

ANTLR_VERSION=4.13.2
ANTLR_TOOLS_VERSION=0.2.2

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
GEN="$ROOT/vsce/server/src/verum/gen"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

runtime="$(node -p "require('$ROOT/vsce/server/package.json').dependencies.antlr4")"
if [ "$runtime" != "$ANTLR_VERSION" ]; then
  echo "vsce/server/package.json pins antlr4 $runtime, but the parser is generated with ANTLR $ANTLR_VERSION"
  exit 1
fi

python3 -m venv "$WORK/venv"
"$WORK/venv/bin/pip" install -q "antlr4-tools==$ANTLR_TOOLS_VERSION"
# Run from the grammar's directory: the generated header names the grammar
# by the path it was given, which must not depend on the checkout.
(cd "$ROOT/hs/grammar" && "$WORK/venv/bin/antlr4" -v "$ANTLR_VERSION" -Dlanguage=TypeScript -no-listener -Xexact-output-dir -o "$WORK/gen" Verum.g4)
if [ "${1:-}" = "--accept" ]; then
  mkdir -p "$GEN"
  cp "$WORK/gen/VerumLexer.ts" "$WORK/gen/VerumParser.ts" "$GEN/"
  echo "regenerated $GEN"
fi
for f in VerumLexer.ts VerumParser.ts; do
  if ! cmp -s "$WORK/gen/$f" "$GEN/$f"; then
    echo "vsce/server/src/verum/gen/$f is not what ANTLR generates from Verum.g4; regenerate with: scripts/check-verum-editor-parser.sh --accept"
    exit 1
  fi
done
echo "generated parser is up to date"

cd "$ROOT/vsce"
npm ci --no-audit --no-fund
# webpack cleans the out directories, so it runs before tsc.
npm run webpack
npm run compile
node server/out/verum/checkCorpus.js "$ROOT"
node scripts/check-verum-highlighting.js "$ROOT"
node server/out/verum/checkCompletion.js "$ROOT"
node server/out/verum/checkHover.js "$ROOT"
node server/out/verum/checkDefinition.js "$ROOT"
node server/out/verum/checkReferences.js "$ROOT"
node server/out/verum/checkRename.js "$ROOT"
node server/out/verum/checkOutline.js "$ROOT"
node server/out/verum/checkSignature.js "$ROOT"
node server/out/verum/checkTokens.js "$ROOT"
node server/out/verum/checkFolding.js "$ROOT"
node server/out/verum/checkFormat.js "$ROOT"
node server/out/verum/checkActions.js "$ROOT"
node server/out/verum/checkHints.js "$ROOT"
