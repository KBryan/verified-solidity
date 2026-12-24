#!/bin/sh
# Run the emitted Solidity under Foundry.  CI-optional: exits 0 with a
# notice when forge is not installed.
#
# Also compiles examples/getUntrackedFunds1 and 2, with `reachc` from PATH, or
# from `stack exec` in hs/.
set -eu

cd "$(dirname "$0")/.."

if ! command -v forge >/dev/null 2>&1; then
  echo "forge not installed; skipping Foundry test"
  exit 0
fi

if [ ! -f build/index.main.sol ]; then
  echo "build/index.main.sol missing; compile first (see README.md)" >&2
  exit 1
fi

if command -v reachc >/dev/null 2>&1; then
  REACHC=$(command -v reachc)
else
  REACHC=$(cd ../../hs && stack exec -- which reachc)
fi

rm -rf foundry-test/scratch
mkdir -p foundry-test/scratch/src foundry-test/scratch/test
cp build/*.sol foundry-test/scratch/src/
cp foundry-test/Stray.t.sol foundry-test/scratch/test/
for ex in getUntrackedFunds1 getUntrackedFunds2; do
  out="$PWD/foundry-test/scratch/$ex"
  (cd "../$ex" && "$REACHC" --disable-reporting --sol --dir-dot-reach "$out/.reach" -o "$out" index.rsh)
  cp "$out/index.main.sol" "foundry-test/scratch/src/$ex.sol"
done

cat > foundry-test/scratch/foundry.toml <<EOT
[profile.default]
src = "src"
test = "test"
out = "out"
evm_version = "paris"
via_ir = true
optimizer = true
isolate = true
EOT

cd foundry-test/scratch
forge test -vv
