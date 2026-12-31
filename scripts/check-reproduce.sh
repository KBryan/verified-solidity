#!/bin/sh
# check-reproduce: verify the Verum playground again from its reports.
#
# usage: scripts/check-reproduce.sh DIR
#
# DIR is what scripts/check-verum-playground.sh left in its OUTDIR, on this
# computer or on another one. `verumc --reproduce` must say `reproduced` for
# each verify.json there, also for the programs that the verifier refuses.
# There must be a report for each program that is not a rejected-*.verum, and
# at least one of a program that failed, so that a missing report is noticed.
# Files of tests, *.test.verum, have no report.
#
# Reports are repeated in parallel, 6 at a time (JOBS overrides this).
#
# Uses `verumc` from PATH, or from `stack exec` in hs/. Needs `z3` and `solc`.

set -eu

ROOT=$(cd "$(dirname "$0")/.." && pwd)
[ "$#" -eq 1 ] || { echo "usage: check-reproduce.sh DIR" >&2; exit 2; }
IN=$(cd "$1" && pwd)
if command -v verumc >/dev/null 2>&1; then
  REACHC=$(command -v verumc)
else
  REACHC=$(cd "$ROOT/hs" && stack exec -- which verumc)
fi
LOGS=$(mktemp -d)
trap 'rm -rf "$LOGS"' EXIT
export REACHC LOGS IN
# The folder that check-verum-playground.sh compiles in
PROGRAMS="$ROOT/examples/verum"
export PROGRAMS

# The first line on stdout is the outcome; progress goes to stderr.
# shellcheck disable=SC2016 # expanded by the inner shell
(cd "$IN" && find . -name '*.verify.json' | sort) | xargs -P "${JOBS:-6}" -I{} sh -c '
  r=${1#./}
  log="$LOGS/$(echo "$r" | tr / _)"
  status=0
  "$REACHC" --reproduce "$IN/$r" --root "$PROGRAMS" >"$log.txt" 2>"$log.err" || status=$?
  if [ "$status" = 0 ]; then
    echo "ok   $r: $(head -n 1 "$log.txt")"
  else
    touch "$log.bad"
    printf "FAIL %s (exit %s)\n%s\n" "$r" "$status" "$(cat "$log.txt" "$log.err" | sed "s/^/     /")"
  fi
' sh {}

bad=$(find "$LOGS" -name '*.bad' | wc -l | tr -d ' ')
for f in "$PROGRAMS"/*/*.verum; do
  p=${f#"$PROGRAMS"/}
  p=${p%.verum}
  case "$p" in
    */rejected-* | *.test) continue ;;
  esac
  if ! ls "$IN/$p"/*.verify.json >/dev/null 2>&1; then
    echo "FAIL $p has no report"
    bad=$((bad + 1))
  fi
done
if ! grep -qs '^reproduced: not verified' "$LOGS"/*.txt; then
  echo "FAIL no report of a program that failed was reproduced"
  bad=$((bad + 1))
fi
[ "$bad" = 0 ] || { echo "$bad problems" >&2; exit 1; }
