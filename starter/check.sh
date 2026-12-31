#!/bin/sh
# Compile and prove each program in src/, make sure that each one in rejected/
# is refused for the reason that it names, and run the tests.
set -eu
cd "$(dirname "$0")"

die() { echo "check.sh: $*" >&2; exit 1; }
for t in verumc forge jq; do
  command -v "$t" >/dev/null 2>&1 || die "$t is not installed, or not in PATH"
done

rm -rf build out cache
for src in src/*.verum; do
  echo "== $src must verify"
  verumc --sol --no-smt-cache --verum-only -o build "$src"
  report="build/$(basename "$src" .verum).main.verify.json"
  # If your contract uses tokens, other contracts or evmRead, vr_assumptions is
  # not empty: read it, and then change its line below to the number you expect.
  jq -e '.vr_verified and .vr_verifyArithmetic and .vr_theoremCount > 0
    and (.vr_assumptions | length == 0)
    and (.vr_cache.enabled | not)' "$report" >/dev/null || die "$report does not meet the policy"
  jq -r '"Proved \(.vr_succeeded) claims. Assumptions to review: \(.vr_assumptions | length)"' "$report"
done

for src in rejected/*.verum; do
  echo "== $src must be refused"
  o="out/rejected/$(basename "$src" .verum)"
  mkdir -p "$o"
  want="$(sed -n 's,^// expect: ,,p' "$src")"
  if verumc --sol --no-smt-cache --verum-only --diagnostics "$o/diagnostics.json" -o "$o" "$src" >"$o/log" 2>&1; then
    die "$src was accepted"
  fi
  got="$(jq -r '"\(.outcome): \([.diagnostics[] | select(.severity == "error")][0].category)"' "$o/diagnostics.json")"
  [ "$got" = "rejected: $want" ] || die "$src: expected 'rejected: $want', got '$got' (see $o/log)"
  for f in "$o"/*.sol; do [ ! -e "$f" ] || die "$src was refused, but there is $f"; done
  echo "Refused, as expected: $want"
done

echo "== tests"
forge test
