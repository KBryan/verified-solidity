#!/bin/sh
# check-verified-examples: compile the curated verified-Solidity examples
# with `reachc --sol`, require a fully verified report, and build each
# emitted contract with the pinned solc (evmVersion paris).
#
# usage: scripts/check-verified-examples.sh [EXAMPLE...]
#
# With no arguments, checks every example listed below. Each one is
# documented in docs/src/guide/verified-solidity-examples/index.md; keep the
# two lists in step. The examples with Foundry tests and companion contracts
# (verified-solidity, verified-solidity-interop, verified-escrow-deadline,
# verified-bank, erc1155-companion, erc8001-atomic-swap) are checked by CI's Foundry step instead.
#
# Uses `reachc` from PATH, or from `stack exec` in hs/ if it is not on PATH.
# Needs `z3` and `solc` on PATH at the versions pinned in DEPS.

set -eu

ROOT=$(cd "$(dirname "$0")/.." && pwd)

if [ "$#" -eq 0 ]; then
  set -- \
    verified-escrow \
    verified-erc20 \
    verified-erc721 \
    verified-name-registry \
    verified-rps \
    verified-tictactoe \
    verified-atomic-swap \
    verified-secured-loan \
    verified-crowdfund \
    verified-fee-splitter
fi

if command -v reachc >/dev/null 2>&1; then
  REACHC=$(command -v reachc)
else
  REACHC=$(cd "$ROOT/hs" && stack exec -- which reachc)
fi

OUT=$(mktemp -d)
trap 'rm -rf "$OUT"' EXIT

FAILED=""
for ex in "$@"; do
  echo "=== $ex"
  dir="$ROOT/examples/$ex"
  build="$OUT/$ex"
  if ! (cd "$dir" && "$REACHC" --disable-reporting --sol -o "$build" index.rsh); then
    FAILED="$FAILED $ex"
    continue
  fi
  if ! python3 - "$build/index.main.verify.json" <<'EOF'
import json, sys
d = json.load(open(sys.argv[1]))
ok = d["vr_verified"] and d["vr_verifyArithmetic"] and d["vr_theoremCount"] > 0
print("theorems: %d, assumptions: %d" % (d["vr_theoremCount"], len(d["vr_assumptions"])))
sys.exit(0 if ok else "verify.json does not report full verification")
EOF
  then
    FAILED="$FAILED $ex"
    continue
  fi
  if ! solc --evm-version paris --optimize --bin -o "$build/solc" "$build/index.main.sol" >/dev/null; then
    echo "solc failed on $build/index.main.sol"
    FAILED="$FAILED $ex"
  fi
done

if [ -n "$FAILED" ]; then
  echo "FAILED:$FAILED"
  exit 1
fi
echo "All $# examples verified and compiled."
