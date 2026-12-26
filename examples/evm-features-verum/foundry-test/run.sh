#!/bin/sh
# Run the emitted Solidity under Foundry.  CI-optional: exits 0 with a
# notice when forge is not installed.
#
# Also compiles ../beacon-root.verum, ../block-hash.verum and the other programs in foundry-test, with `reachc` from PATH, or from `stack exec` in
# hs/.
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
cp build/index.main.sol foundry-test/scratch/src/
cp foundry-test/*.t.sol foundry-test/scratch/test/
cp foundry-test/p256-vectors.txt foundry-test/scratch/
(
  cd foundry-test
  for program in ../beacon-root.verum ../block-hash.verum deploy.verum number-only.verum reads.verum twice.rsh clz.verum blobhash.verum; do
    name=$(basename "${program%.*}")
    "$REACHC" --disable-reporting --sol --dir-dot-reach scratch/.reach -o "scratch/$name" "$program"
    cp "scratch/$name/$name.main.sol" scratch/src/
  done
)

# Everything is compiled for paris, as the compiler does. The tests choose the
# hardfork that it runs on.
cat > foundry-test/scratch/foundry.toml <<EOT
[profile.default]
src = "src"
test = "test"
out = "out"
evm_version = "paris"
via_ir = true
optimizer = true
gas_limit = 30000000000
fs_permissions = [{ access = "read", path = "./p256-vectors.txt" }]
EOT

cd foundry-test/scratch
forge test -vv
