#!/bin/sh
# check-verum-playground: check the Verum playground in examples/verum.
#
# usage: scripts/check-verum-playground.sh [OUTDIR]
#
# 1. Each program must verify under `reachc --sol --verum-only`, and warn that
#    money can get stuck only where STUCK, below, says so.
# 2. Each rejected-*.verum must be refused, its first diagnostic must have the
#    category its `// expect:` line names, and no Solidity may be emitted.
# 3. The emitted contracts must pass examples/verum/foundry-test (skipped,
#    with a notice, when forge is not installed): as Foundry compiles them, and
#    with the bytecode whose digest is in the report.
#
# Files of tests, *.test.verum, are not programs: check-verum-tests.py runs them.
#
# Artifacts and diagnostics are left in OUTDIR if one is given. Programs
# compile in parallel, 6 at a time (JOBS overrides this).
#
# Uses `reachc` from PATH, or from `stack exec` in hs/. Needs `z3`, `solc` and
# `python3`.

set -eu

ROOT=$(cd "$(dirname "$0")/.." && pwd)
if command -v reachc >/dev/null 2>&1; then
  REACHC=$(command -v reachc)
else
  REACHC=$(cd "$ROOT/hs" && stack exec -- which reachc)
fi
export REACHC

if [ "$#" -gt 0 ]; then
  mkdir -p "$1"
  OUT=$(cd "$1" && pwd)
else
  OUT=$(mktemp -d)
  trap 'rm -rf "$OUT"' EXIT
fi
export OUT

cd "$ROOT/examples/verum"

# shellcheck disable=SC2016 # expanded by the inner shell
find . -name '*.verum' ! -name '*.test.verum' | sort | xargs -P "${JOBS:-6}" -I{} sh -c '
  f=${1#./}
  o="$OUT/$(dirname "$f")/$(basename "$f" .verum)"
  mkdir -p "$o"
  "$REACHC" --disable-reporting --sol --verum-only --diagnostics "$o/diagnostics.json" \
    --dir-dot-reach "$o/.reach" -o "$o" "$f" >"$o/log" 2>&1 || true
' sh {}

python3 - "$OUT" <<'EOF'
import glob, json, os, sys

out, bad = sys.argv[1], 0
# The account that each program needs to pay its money out. It is a limit of the
# program that its text, or Liveness.t.sol, explains.
STUCK = {
    "08-escrow/index.verum": ["Buyer"],
    "09-auction/index.verum": ["Seller"],
    "foundry-test/caller-rules.verum": ["Merchant"],
    "merchant-treasury/index.verum": ["Merchant"],
    "merchant-treasury/corrected.verum": ["Merchant"],
}
for f in sorted(glob.glob("*/*.verum")):
    if f.endswith(".test.verum"):
        continue
    o = os.path.join(out, f[: -len(".verum")])
    sol = glob.glob(o + "/*.sol")
    try:
        d = json.load(open(o + "/diagnostics.json"))
    except (OSError, ValueError) as e:
        d = {"outcome": "no diagnostics: %s" % e, "verified": False, "apps": [], "diagnostics": []}
    errs = [x for x in d["diagnostics"] if x["severity"] == "error"]
    if os.path.basename(f).startswith("rejected-"):
        want = [ln[11:].strip() for ln in open(f) if ln.startswith("// expect: ")]
        got = errs[0]["category"] if errs else None
        ok = d["outcome"] == "rejected" and len(want) == 1 and got == want[0] and not sol
        note = "%s: %s (expected %s)" % (d["outcome"], got, want)
    else:
        n = sum(a["theorems"]["proved"] for a in d["apps"])
        stuck = [s["needs"] for x in d["diagnostics"] for s in x["stuckFunds"] or []]
        ok = d["outcome"] == "success" and d["verified"] and n > 0 and len(sol) == 1 and stuck == STUCK.get(f, [])
        note = "%s: %d theorems%s" % (d["outcome"], n, "; needs " + ", ".join(map(str, stuck)) if stuck else "")
    bad += not ok
    print("%s %s: %s" % ("ok  " if ok else "FAIL", f, note))
sys.exit("%d programs did not behave as expected" % bad if bad else 0)
EOF

if ! command -v forge >/dev/null 2>&1; then
  echo "forge not installed; skipping the behavioural tests"
  exit 0
fi

W="$OUT/foundry"
rm -rf "$W"
mkdir -p "$W/src"
cp -R foundry-test/test "$W/test"
for d in */index.verum; do
  d=${d%/index.verum}
  cp "$OUT/$d/index/index.main.sol" "$W/src/$d.sol"
done
cp "$OUT/merchant-treasury/corrected/corrected.main.sol" "$W/src/merchant-treasury-corrected.sol"
cp "$OUT/foundry-test/caller-rules/caller-rules.main.sol" "$W/src/caller-rules.sol"
cp "$OUT/foundry-test/operations/operations.main.sol" "$W/src/operations.sol"
cat >"$W/foundry.toml" <<EOF
[profile.default]
src = "src"
test = "test"
out = "out"
evm_version = "paris"
via_ir = true
optimizer = true
fs_permissions = [{ access = "read", path = "./out" }]
EOF
(cd "$W" && forge test)

# In a folder without the contracts, so that no test can use another bytecode
E="$OUT/foundry-emitted"
rm -rf "$E"
mkdir -p "$E/src"
cp -R foundry-test/test "$E/test"
sed 's#"./out"#"./"#' "$W/foundry.toml" >"$E/foundry.toml"
set --
for d in "$ROOT"/examples/verum/*/index.verum; do
  d=$(basename "${d%/index.verum}")
  set -- "$@" "$d=$OUT/$d/index/index.main.sol"
done
"$ROOT/scripts/emitted_bytecode.py" "$E" "$@" \
  "merchant-treasury-corrected=$OUT/merchant-treasury/corrected/corrected.main.sol" \
  "caller-rules=$OUT/foundry-test/caller-rules/caller-rules.main.sol" \
  "operations=$OUT/foundry-test/operations/operations.main.sol"
cd "$E"
forge test
