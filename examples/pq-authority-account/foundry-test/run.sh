#!/bin/sh
# Differential test of the emitted Solidity against the original contract,
# under Foundry. CI-optional: exits 0 with a notice when forge is not installed.
#
# The original needs OpenZeppelin Contracts 5.x: set OZ5_DIR to a checkout
# (the directory holding contracts/), or the script clones v5.5.0.
set -eu

cd "$(dirname "$0")/.."

if ! command -v forge >/dev/null 2>&1; then
  echo "forge not installed; skipping Foundry test"
  exit 0
fi

for f in index.main index.inspect verifier.main; do
  if [ ! -f build/$f.sol ]; then
    echo "build/$f.sol missing; compile first (see README.md)" >&2
    exit 1
  fi
done

S=foundry-test/scratch
rm -rf "$S/src" "$S/test"
mkdir -p "$S/src/original" "$S/test" "$S/lib"
cp build/index.main.sol build/index.inspect.sol build/verifier.main.sol "$S/src/"
cp foundry-test/original/*.sol "$S/src/original/"
cp foundry-test/Port.t.sol "$S/test/"
cp foundry-test/lms.py "$S/"

if [ -n "${OZ5_DIR:-}" ]; then
  rm -f "$S/lib/openzeppelin-contracts"
  ln -s "$OZ5_DIR" "$S/lib/openzeppelin-contracts"
elif [ ! -d "$S/lib/openzeppelin-contracts" ]; then
  git clone --quiet --depth 1 --branch v5.5.0 \
    https://github.com/OpenZeppelin/openzeppelin-contracts.git "$S/lib/openzeppelin-contracts"
fi

cat > "$S/foundry.toml" <<EOF
[profile.default]
src = "src"
test = "test"
out = "out"
libs = ["lib"]
remappings = ["@openzeppelin/contracts/=lib/openzeppelin-contracts/contracts/"]
solc_version = "0.8.30"
evm_version = "cancun"
via_ir = true
optimizer = true
ffi = true
EOF

cd "$S"
forge build --sizes 2>&1 | grep -E "ReachContract|PQAuthorityAccount|Contract  |verifier|index" || true
forge test -vv "$@"
