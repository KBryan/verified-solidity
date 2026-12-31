#!/bin/sh
# check-verum-differential: compare emitted contracts with the reference
# interpreter of Verum (hs/app/verum-interp), on random calls.
#
# usage: scripts/check-verum-differential.sh [--self-test] [--replay CASE] [OUTDIR]
#
# Each program must verify under `verumc --sol`. The interpreter runs the
# source, without the compiler's lowering, and chooses calls. The same calls
# are made on the emitted contract, on a local EVM. Then what happened is
# compared: whether each call is accepted, its answer, who is paid, what is
# held, events, views, maps, and whether the program has ended.
#
# SEED (1), SEQUENCES (100 for each program), CALLS (16 in each sequence) and
# PROGRAMS (names, such as merchant-treasury) override what is run. The same
# SEED makes the same calls. The cases recorded in
# research/verum/evidence/differential/cases are run too.
#
# OUTDIR gets report.json, and a short case for each disagreement. --replay
# runs one such case, and prints each call. --self-test checks this check,
# always with the same calls.
#
# Exit codes: 0, everything agrees; 1, a disagreement, or a proved claim that
# is false; 2, this command was not used as it says; 3, something could not be
# compared. Documented in research/verum/assurance/differential-testing.md.
#
# Uses `verumc` and `verum-interp` from PATH, or from `stack` in hs/. Needs
# `z3`, `solc`, `python3` and `forge`.

set -eu

ROOT=$(cd "$(dirname "$0")/.." && pwd)

# tool NAME: where it is; it is built if need be.
tool() {
  if command -v "$1" >/dev/null 2>&1; then
    command -v "$1"
  else
    (cd "$ROOT/hs" && stack build --fast "reach:exe:$1" >&2 && stack exec -- which "$1")
  fi
}
REACHC=$(tool verumc)
INTERP=$(tool verum-interp)
export REACHC INTERP
exec python3 "$ROOT/scripts/verum-differential.py" "$@"
