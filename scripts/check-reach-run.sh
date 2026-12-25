#!/bin/sh
# check-reach-run: which program `reach run` compiles.
#
# usage: scripts/check-reach-run.sh
#
# Reads the shell script that `reach run` would execute, so it needs neither
# Docker nor a network, and compiles nothing. Uses `reach` from
# `stack exec` in hs/, or the executable that REACH_EXE names.
set -eu

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
REACH_EXE="${REACH_EXE:-$(cd "$ROOT/hs" && stack exec -- which reach)}"
W="$(mktemp -d)"
trap 'rm -r "$W"' EXIT
bad=0
n=0

# project FILE...: a new directory with these files, as the current one
project () {
  n=$((n + 1))
  mkdir -p "$W/$n"
  cd "$W/$n"
  for f in "$@"; do
    mkdir -p "$(dirname "$f")"
    touch "$f"
  done
}

# built FILE SECONDS: a backend that is newer than every source, or older
built () {
  mkdir -p "$(dirname "$1")"
  touch -t "$2" "$1"
}
NEWER=203001010000
OLDER=200001010000

run () {
  mkdir -p "$W/tmp" "$W/config"
  REACH_EX=reach REACH_CONNECTOR_MODE=ETH-devnet REACH_VERSION="${IMAGES:-}" "$REACH_EXE" \
    --dir-embed="$ROOT/hs/app/reach/embed" \
    --dir-project-container="$PWD" --dir-project-host="$PWD" \
    --dir-tmp-container="$W/tmp" --dir-tmp-host="$W/tmp" \
    --dir-config-container="$W/config" --dir-config-host="$W/config" \
    --emit-raw --disable-reporting run "$@" > "$W/out" 2>&1
}

fail () {
  echo "FAIL $1"
  sed 's/^/  | /' "$W/out" | tail -5
  bad=1
}

# compiles WHAT SOURCE ARGS...: SOURCE is compiled, or nothing if it is `-`
compiles () {
  what="$1"
  want="$2"
  shift 2
  if ! run "$@"; then
    fail "$what: refused"
    return
  fi
  got="$(sed -n 's/^ *reach --disable-reporting compile //p' "$W/out")"
  if [ "${got:--}" = "$want" ]; then echo "ok   $what"; else fail "$what: compiles '$got', not '$want'"; fi
}

# starts WHAT ARGS: the last run gives the frontend these arguments
starts () {
  if grep -qF -- "--rm reach-app-$n $2" "$W/out"; then echo "ok   $1"; else fail "$1"; fi
}

# refuses WHAT MESSAGE ARGS...
refuses () {
  what="$1"
  want="$2"
  shift 2
  if run "$@"; then
    fail "$what: accepted"
  elif ! grep -qF -- "$want" "$W/out"; then
    fail "$what: refused, without saying '$want'"
  elif [ -e package.json ] || [ -e Dockerfile ]; then
    fail "$what: refused, but left files behind"
  else
    echo "ok   $what"
  fi
}

project index.rsh index.mjs
compiles "a Reach program" ./index.rsh
project index.verum index.mjs
compiles "a Verum program" ./index.verum
project shop.verum shop.mjs
compiles "a Verum program by name" ./shop.verum shop
starts "its frontend" "'shop'"
project shop.verum shop.mjs
compiles "a Verum program by file name" ./shop.verum shop.verum one two
starts "its frontend, with arguments" "'shop' 'one' 'two'"
project shop.rsh shop.mjs
compiles "a Reach program by file name" ./shop.rsh shop.rsh
project sub/index.verum sub/index.mjs
compiles "a Verum program in a directory" sub/index.verum sub

project index.verum index.mjs
built build/index.main.mjs $NEWER
compiles "a Verum program that is already compiled" -
project index.verum index.mjs
built build/index.main.mjs $OLDER
compiles "a Verum program that has changed" ./index.verum

# Both would write build/index.main.mjs, so guessing could run the wrong one.
project index.rsh index.verum index.mjs
refuses "both, without saying which" "both index.rsh and index.verum"
project index.rsh index.verum index.mjs
built build/index.main.mjs $NEWER
compiles "both, by file name, though something is compiled" ./index.verum index.verum
project index.rsh index.verum index.mjs
built build/index.main.mjs $NEWER
compiles "the other one, likewise" ./index.rsh index.rsh

project index.mjs
refuses "no program" "index.rsh or index.verum"
project shop.rsh shop.mjs
refuses "a file name that does not exist" "shop.verum doesn't exist" shop.verum
project index.verum
refuses "no frontend" "index.mjs doesn't exist"

# The compiler has versions that the Docker images do not: there are none after
# the original Reach's.
. "$ROOT/VERSION"
for IMAGES in "" stable "$MAJOR.$MINOR"; do
  project index.verum index.mjs
  what="Docker images for REACH_VERSION='$IMAGES'"
  if ! run; then
    fail "$what"
  elif ! grep -qF "reachsh/runner:$STABLE" Dockerfile || ! grep -qF "reachsh/devnet-eth:$STABLE" "$W/tmp/docker-compose.yml"; then
    fail "$what: not $STABLE"
  else
    echo "ok   $what"
  fi
done

exit "$bad"
