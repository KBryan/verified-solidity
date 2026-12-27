#!/bin/sh
# check-verum-videos: check that the programs in videos/ still print what the
# scripts of the videos show.
#
# usage: scripts/check-verum-videos.sh [--accept]
#
# Each videos/programs/N.verum is compiled as index.verum, as a viewer does.
# What `reach-sol` prints, its exit status and the files it leaves in build/
# must be the same as in N.txt. With --accept, N.txt is written instead.
#
# Uses `reachc` from PATH, or from `stack exec` in hs/. Needs `z3` and `solc`.

set -eu

ROOT=$(cd "$(dirname "$0")/.." && pwd)
ACCEPT=""
case "${1:-}" in
  "") ;;
  --accept) ACCEPT=1 ;;
  *) echo "usage: check-verum-videos.sh [--accept]" >&2; exit 1 ;;
esac

if [ -z "${REACHC:-}" ]; then
  REACHC=$(command -v reachc || (cd "$ROOT/hs" && stack exec -- which reachc))
fi
export REACHC

T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT
bad=0

# Video 3 starts from the playground's first program.
cmp "$ROOT/examples/verum/01-hello/index.verum" "$ROOT/videos/programs/1-hello.verum" || bad=1

mkdir "$T/work"
cd "$T/work"
# In order and in one directory, because video 3 shows that a failure removes
# the Solidity of the version before it.
for f in "$ROOT"/videos/programs/*.verum; do
  n=$(basename "$f" .verum)
  cp "$f" index.verum
  {
    s=0
    "$ROOT/scripts/reach-sol" --no-smt-cache index.verum 2>&1 || s=$?
    echo "exit status $s"
    echo "build:"
    ls build
  } >"$T/$n.txt"
  if [ -n "$ACCEPT" ]; then
    cp "$T/$n.txt" "$ROOT/videos/programs/$n.txt"
    echo "wrote videos/programs/$n.txt"
  elif diff -u "$ROOT/videos/programs/$n.txt" "$T/$n.txt"; then
    echo "ok   $n"
  else
    echo "FAIL $n"
    bad=1
  fi
done
exit "$bad"
