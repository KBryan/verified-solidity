#!/usr/bin/env bash
# Deploys ../index.verum and token.rsh to a private Algorand devnet and tests
# them; see ../README.md.
set -euo pipefail

HERE="$(cd "$(dirname "$0")" && pwd -P)"
ROOT="$(cd "$HERE/../../.." && pwd -P)"
# Published as reachsh/runner:0.1.13
RUNNER_IMAGE=reachsh/runner@sha256:fb08ce9870230b1975231d55384f5b40587cb21817c958f67176bd61e66f63f0
# The devnet image is the one that provides `goal`
DEVNET_IMAGE="$(REACH_GOAL_PRINT_IMAGE=1 "$ROOT/scripts/goal-devnet")"

die() { echo "devnet-test: $*" >&2; exit 1; }

for tool in docker z3 solc; do
  command -v "$tool" >/dev/null 2>&1 || die "$tool is required; see README.md"
done
docker info >/dev/null 2>&1 || die "the Docker daemon is not running"

REACHC="${REACHC:-$(command -v reachc || true)}"
if [ -z "$REACHC" ]; then
  # shellcheck disable=SC2012 # the newest build; paths have no odd characters
  REACHC="$(ls -t "$ROOT"/hs/.stack-work/install/*/*/*/bin/reachc 2>/dev/null | head -1 || true)"
fi
[ -x "$REACHC" ] || die "reachc not found; build it (cd hs && make hs-build) or set REACHC"

# Not in the repository: Docker Desktop on macOS cannot read ~/Documents.
WORK="$(cd "$(mktemp -d)" && pwd -P)"
ID="escrow-verum-algo-$$"
cleanup() {
  rc=$?
  trap - EXIT
  [ "$rc" = 0 ] || docker logs "$ID-node" >"$WORK/node.log" 2>&1 || true
  docker rm -f "$ID-node" "$ID-test" >/dev/null 2>&1 || true
  docker network rm "$ID" >/dev/null 2>&1 || true
  if [ "$rc" = 0 ]; then rm -rf "$WORK"; else echo "devnet-test: logs kept in $WORK" >&2; fi
  exit "$rc"
}
trap cleanup EXIT
trap 'exit 130' INT TERM

# --internal: no access to the internet
docker network create --internal "$ID" >/dev/null
docker run -d --name "$ID-node" --network "$ID" --network-alias devnet \
  -e REACH_DISABLE_REPORTING=1 "$DEVNET_IMAGE" >/dev/null

mkdir "$WORK/bin" "$WORK/tmp"
ln -s "$ROOT/scripts/goal-devnet" "$WORK/bin/goal"
cp "$HERE/../index.verum" "$HERE/token.rsh" "$HERE/test.mjs" "$WORK/"
compile() {
  (cd "$WORK" && PATH="$WORK/bin:$PATH" TMPDIR="$WORK/tmp" "$REACHC" --disable-reporting "$1") >"$WORK/$1.log" 2>&1 \
    || { tail -20 "$WORK/$1.log" >&2; die "reachc $1 failed"; }
}
compile index.verum
compile token.rsh

# Under /app, where the image keeps @reach-sh/stdlib
docker run --rm --name "$ID-test" --network "$ID" \
  -v "$WORK:/app/test:ro" -w /app/test --entrypoint timeout \
  -e ALGO_SERVER=http://devnet -e ALGO_PORT=4180 \
  -e ALGO_INDEXER_SERVER=http://devnet -e ALGO_INDEXER_PORT=8980 \
  -e ALGO_NODE_WRITE_ONLY=no -e REACH_ISOLATED_NETWORK=yes -e REACH_NO_WARN=Y \
  "$RUNNER_IMAGE" 300 node test.mjs
