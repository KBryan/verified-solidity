#!/usr/bin/env bash
# Optional cross-check of the verified-solidity example; see README.md.
#
# Compiles ../index.rsh three ways (Solidity on an EVM, Reach's own ALGO
# connector, and that same Solidity through puya-sol) and compares behavior.
set -euo pipefail

HERE="$(cd "$(dirname "$0")" && pwd -P)"
ROOT="$(cd "$HERE/../../.." && pwd -P)"

# Bump together with a full run: puya-sol is pre-release and unaudited.
PUYA_SOL_REPO=https://github.com/algorandfoundation/puya-sol.git
PUYA_SOL_COMMIT=8285292d4197c786ec7d5c4c5635bb8f69b29cbc
ALGOD_IMAGE=algorand/algod@sha256:6b42341b5b426cf68083a7292fd17e95dd4d14026918d6b8703c4f980018d0d5 # 5.1.2
# reachc reads the "mapping" key of goal's source maps, which goal 5.1.2 no
# longer writes, so Reach's TEAL is assembled with the Reach devnet's goal.
GOAL_IMAGE=reachsh/devnet-algo@sha256:59f7bb94f529472e45ddde3774e857e5b36dfb79648f9b710f403b289f533f89

# Not under the repository: Docker Desktop on macOS cannot read ~/Documents.
CACHE="${CROSS_CHECK_DIR:-${XDG_CACHE_HOME:-$HOME/.cache}/verified-solidity/cross-check}"

die() { echo "cross-check: $*" >&2; exit 1; }

for tool in docker git uv solc z3 anvil curl; do
  command -v "$tool" >/dev/null 2>&1 || die "$tool is required; see README.md"
done
docker info >/dev/null 2>&1 || die "the Docker daemon is not running"

REACHC="${REACHC:-$(command -v reachc || true)}"
if [ -z "$REACHC" ]; then
  # shellcheck disable=SC2012 # the newest build; paths have no odd characters
  REACHC="$(ls -t "$ROOT"/hs/.stack-work/install/*/*/*/bin/reachc 2>/dev/null | head -1 || true)"
fi
[ -x "$REACHC" ] || die "reachc not found; build it (cd hs && make hs-build) or set REACHC"

mkdir -p "$CACHE"
CACHE="$(cd "$CACHE" && pwd -P)"
WORK="$(mktemp -d "$CACHE/run.XXXXXX")"
SRC="$CACHE/puya-sol"
ID="reach-cross-check-$$"
cleanup() {
  rc=$?
  trap - EXIT
  # shellcheck disable=SC2046 # one word per background job: Anvil, compiles
  kill $(jobs -p) 2>/dev/null || true
  docker rm -f "$ID-algod" "$ID-build" >/dev/null 2>&1 || true
  if [ "$rc" = 0 ]; then rm -rf "$WORK"; else echo "cross-check: logs kept in $WORK" >&2; fi
  exit "$rc"
}
trap cleanup EXIT
trap 'exit 130' INT TERM

# --- puya-sol, built once per pinned commit and toolchain image
if [ "$(git -C "$SRC" rev-parse HEAD 2>/dev/null || true)" != "$PUYA_SOL_COMMIT" ]; then
  echo "Fetching puya-sol $PUYA_SOL_COMMIT"
  [ -d "$SRC/.git" ] || git clone -q --no-checkout "$PUYA_SOL_REPO" "$SRC"
  git -C "$SRC" fetch -q origin "$PUYA_SOL_COMMIT"
  git -C "$SRC" checkout -q "$PUYA_SOL_COMMIT"
fi
git -C "$SRC" submodule update --init --recursive --jobs 4 >"$WORK/submodules.log" 2>&1 \
  || die "could not fetch puya-sol's submodules"

IMAGE=reach-cross-check:toolchain
docker build -q -t "$IMAGE" "$HERE" >"$WORK/image.log" 2>&1 || die "could not build the toolchain image"
KEY="${PUYA_SOL_COMMIT:0:12}"
BUILD="reach-cross-check-build-$KEY"
# A compile job peaks at about 1.2 GB, so size the build to Docker's memory.
MEM_GB=$(($(docker info --format '{{.MemTotal}}') / 1073741824))
JOBS="${CROSS_CHECK_JOBS:-$((MEM_GB / 2))}"
[ "$JOBS" -ge 1 ] || JOBS=1
[ -n "${CROSS_CHECK_JOBS:-}" ] || [ "$JOBS" -le 6 ] || JOBS=6

if ! docker run --rm -v "$BUILD:/build" "$IMAGE" test -e /build/.complete; then
  echo "Building puya-sol with $JOBS jobs (first run only; this is slow)"
  # GCC 14 reports a false maybe-uninitialized in solc's bundled range-v3,
  # which solc's -Werror would otherwise make fatal.
  docker run --rm --name "$ID-build" -v "$SRC:/src" -v "$BUILD:/build" \
    -e UV_PROJECT_ENVIRONMENT=/build/venv -e UV_PYTHON_INSTALL_DIR=/build/python -e UV_LINK_MODE=copy \
    "$IMAGE" sh -euc '
      git config --global --add safe.directory "*"
      cmake -S /src -B /build/cmake -DCMAKE_BUILD_TYPE=Release \
        -DCMAKE_CXX_FLAGS=-Wno-error=maybe-uninitialized
      cmake --build /build/cmake -j"$1"
      ctest --test-dir /build/cmake --output-on-failure
      cd /src/puya && uv sync --frozen
      touch /build/.complete' sh "$JOBS" >"$WORK/build.log" 2>&1 \
    || { tail -30 "$WORK/build.log" >&2; die "puya-sol did not build"; }
fi

# --- A private development-mode Algorand node on a free loopback port
mkdir -p "$WORK/bin" "$WORK/algo" "$WORK/sol" "$WORK/arc4" "$WORK/evm"
cat >"$WORK/config.json" <<'JSON'
{"Version":12,"GossipFanout":1,"EndpointAddress":"0.0.0.0:8080","DNSBootstrapID":"","IncomingConnectionsLimit":0,"Archival":false,"EnableDeveloperAPI":true}
JSON
TOKEN="$(printf 'a%.0s' {1..64})"
docker run -d --name "$ID-algod" -p 127.0.0.1::8080 \
  -e DEV_MODE=1 -e START_KMD=1 -e TOKEN="$TOKEN" \
  -v "$WORK/config.json:/etc/algorand/config.json:ro" \
  "$ALGOD_IMAGE" >/dev/null
# The ALGO connector runs `goal clerk compile` in its output directory.
cat >"$WORK/bin/goal" <<SH
#!/bin/sh
exec docker run --rm --user "$(id -u):$(id -g)" -v "$WORK:$WORK" -w "\$(pwd -P)" --entrypoint /bin/goal "$GOAL_IMAGE" "\$@"
SH
chmod +x "$WORK/bin/goal"

# --- Compile
echo "Compiling index.rsh with $REACHC"
cp "$HERE/../index.rsh" "$WORK/sol/"
sed 's/connectors: \[ETH\]/connectors: [ETH, ALGO]/' "$HERE/../index.rsh" >"$WORK/algo/index.rsh"
grep -q 'connectors: \[ETH, ALGO\]' "$WORK/algo/index.rsh" || die "could not add the ALGO connector to index.rsh"
(cd "$WORK/sol" && "$REACHC" --sol index.rsh) >"$WORK/sol.log" 2>&1 & P1=$!
(cd "$WORK/algo" && PATH="$WORK/bin:$PATH" "$REACHC" index.rsh) >"$WORK/algo.log" 2>&1 & P2=$!
wait "$P1" || { tail -20 "$WORK/sol.log" >&2; die "reachc --sol failed"; }
wait "$P2" || { tail -20 "$WORK/algo.log" >&2; die "reachc with the ALGO connector failed"; }

puya_sol() {
  docker run --rm --user "$(id -u):$(id -g)" -e HOME=/tmp -e PYTHONDONTWRITEBYTECODE=1 \
    -v "$WORK:/work" -v "$SRC:/src:ro" -v "$BUILD:/build:ro" "$IMAGE" \
    /build/cmake/puya-sol --source /work/sol/build/index.main.sol --output-dir "/work/$1" \
    --puya-path /build/venv/bin/puya --contract-abi "$1" >"$WORK/puya-$1.log" 2>&1
}
puya_sol arc4 & P1=$!
puya_sol evm & P2=$!
wait "$P1" || { tail -20 "$WORK/puya-arc4.log" >&2; die "puya-sol (arc4) failed"; }
wait "$P2" || { tail -20 "$WORK/puya-evm.log" >&2; die "puya-sol (evm) failed"; }

# --- Run
ALGOD_URL="http://$(docker port "$ID-algod" 8080/tcp | head -1)"
ANVIL_PORT="$(uv run --no-project -q python -c 'import socket; s = socket.socket(); s.bind(("127.0.0.1", 0)); print(s.getsockname()[1])')"
anvil --host 127.0.0.1 --port "$ANVIL_PORT" --silent >"$WORK/anvil.log" 2>&1 &
ANVIL_PID=$!
ready() {
  docker exec "$ID-algod" goal account list >/dev/null 2>&1 \
    && curl -sf -H "X-Algo-API-Token: $TOKEN" "$ALGOD_URL/v2/status" >/dev/null \
    && curl -sf -H 'Content-Type: application/json' -o /dev/null \
      -d '{"jsonrpc":"2.0","id":1,"method":"eth_chainId","params":[]}' "http://127.0.0.1:$ANVIL_PORT"
}
for _ in $(seq 120); do
  if ready; then break; fi
  kill -0 "$ANVIL_PID" 2>/dev/null || die "anvil exited"
  sleep 0.5
done
ready || die "the test networks did not start"

PYTHONPATH="$SRC/tests/solidity-semantic-tests" PYTHONDONTWRITEBYTECODE=1 \
  uv run --no-project -q --python 3.12 --with-requirements "$SRC/tests/requirements.txt" \
  python "$HERE/crosscheck.py" --work "$WORK" --anvil "http://127.0.0.1:$ANVIL_PORT" \
  --algod "$ALGOD_URL" --algod-token "$TOKEN" --algod-container "$ID-algod"
