#!/bin/sh
# check-starter: check the project in starter/, which new users copy.
#
# usage: scripts/check-starter.sh           with the verumc in PATH
#        scripts/check-starter.sh --clean   as a new user, and time it
#
# Without an option: starter/check.sh must pass, its tests must run the bytecode
# whose digest is in the report, and a mistake that verifies must fail a test.
# Needs verumc, z3, solc, forge, jq and python3.
#
# --clean runs the commands of starter/README.md in an empty home folder. They
# install the latest release, and clone this checkout instead of GitHub's.
set -eu
ROOT=$(cd "$(dirname "$0")/.." && pwd)
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT

# The commands after the marker in a README
commands() {
  awk '/^<!-- quick-start -->$/ {on = 1; next} on && /^```sh$/ {code = 1; next} on && /^```$/ {exit} code' "$1"
}

commands "$ROOT/starter/README.md" >"$T/commands"
commands "$ROOT/README.md" >"$T/readme"
grep -qx './check.sh' "$T/commands" || { echo "no commands in starter/README.md" >&2; exit 1; }
cmp "$T/commands" "$T/readme" || { echo "README.md and starter/README.md have different commands" >&2; exit 1; }

if [ "${1:-}" = --clean ]; then
  mkdir "$T/home"
  export HOME="$T/home" SHELL="${SHELL:-/bin/bash}"
  git config --global url."file://$ROOT".insteadOf https://github.com/KBryan/verified-solidity.git
  git config --global --add safe.directory '*'
  start=$(date +%s)
  # As if typed: each line is shown, and the first that fails ends it
  (cd "$HOME" && bash -exo pipefail "$T/commands")
  s=$(($(date +%s) - start))
  echo "From nothing to a verified contract that passes its tests: $s seconds"
  [ -z "${GITHUB_STEP_SUMMARY:-}" ] || echo "$(uname -sm): $s seconds, all downloads included" >>"$GITHUB_STEP_SUMMARY"
  exit 0
fi

export PATH="$ROOT/scripts:$PATH"
cp -R "$ROOT/starter" "$T/right"
"$T/right/check.sh"
python3 - "$T/right" <<'EOF'
import hashlib, json, sys

code = json.load(open(sys.argv[1] + "/out/TipJar.main.sol/ReachContract.json"))["bytecode"]["object"]
report = json.load(open(sys.argv[1] + "/build/TipJar.main.verify.json"))
if hashlib.sha256(bytes.fromhex(code[2:])).hexdigest() != report["vr_outputs"]["creationCode"]["sha256"]:
    sys.exit("the tests did not run the bytecode in the report: compare foundry.toml with vr_solc")
print("ok   the tests ran the bytecode in the report")
EOF

cp -R "$ROOT/starter" "$T/anyone"
sed 's/api Admin by Owner/api Admin by anyone/' "$ROOT/starter/src/TipJar.verum" >"$T/anyone/src/TipJar.verum"
! cmp -s "$ROOT/starter/src/TipJar.verum" "$T/anyone/src/TipJar.verum" || { echo "nothing was changed" >&2; exit 1; }
if "$T/anyone/check.sh" >"$T/log" 2>&1; then
  echo "no test noticed that anyone can withdraw" >&2
  exit 1
fi
if ! grep -q '^Proved' "$T/log" || ! grep -q 'FAIL.*testFuzz_nobodyElseCanWithdraw' "$T/log"; then
  cat "$T/log"
  exit 1
fi
echo "ok   if anyone can withdraw, it verifies and a test fails, as the README says"
