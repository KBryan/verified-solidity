#!/bin/sh
# check-reach-rpc: what `reach rpc-server` and `reach rpc-run` refuse on a live
# network, and whether others can see the API key.
#
# usage: scripts/check-reach-rpc.sh
#
# Starts no server: `docker` and `curl` are stubs, so it needs neither Docker
# nor a network. Uses `reach` from `stack exec` in hs/, or the executable that
# REACH_EXE names.
# shellcheck disable=SC2329 # `check` calls the functions
set -eu

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
REACH_EXE="${REACH_EXE:-$(cd "$ROOT/hs" && stack exec -- which reach)}"
W="$(mktemp -d)"
trap 'rm -r "$W"' EXIT
export W XDG_CONFIG_HOME="$W/config"
mkdir -p "$W/tmp" "$W/config" "$W/bin"
unset REACH_VERSION REACH_DEBUG REACH_DOCKER REACH_RPC_KEY REACH_RPC_TLS_KEY \
  REACH_RPC_TLS_CRT REACH_RPC_TLS_REJECT_UNVERIFIED
OWN=a-key-of-its-own
bad=0
n=0

# project: a new directory, as the current one
project () {
  n=$((n + 1))
  mkdir -p "$W/$n"
  cd "$W/$n"
}

# check WHAT COMMAND...
check () {
  what="$1"
  shift
  if "$@"; then
    echo "ok   $what"
  else
    echo "FAIL $what"
    sed 's/^/  | /' "$W/out" | tail -5
    bad=1
  fi
}

# launcher ARGS...: writes the script that `reach` would run to $W/out
launcher () {
  REACH_EX=reach "$REACH_EXE" \
    --dir-embed="$ROOT/hs/app/reach/embed" \
    --dir-project-container="$PWD" --dir-project-host="$PWD" \
    --dir-tmp-container="$W/tmp" --dir-tmp-host="$W/tmp" \
    --dir-config-container="$W/config" --dir-config-host="$W/config" \
    --emit-raw --disable-reporting "$@" > "$W/out" 2>&1
}

# refuses MESSAGE ARGS...: the launcher does, and leaves no files behind
refuses () {
  want="$1"
  shift
  before="$(ls -R)"
  ! launcher "$@" && grep -qF -- "$want" "$W/out" && [ "$(ls -R)" = "$before" ]
}

# accepts WARNINGS ARGS...: the launcher does, with so many warnings
accepts () {
  want="$1"
  shift
  launcher "$@" && [ "$(grep -c '^Warning! ' "$W/out")" -eq "$want" ]
}

for command in "rpc-server" "rpc-run true"; do
  # shellcheck disable=SC2086 # $command is a command and its arguments
  set -- $command
  project
  export REACH_CONNECTOR_MODE=ETH-live
  check "$1, live: not with the development key" refuses "a key of your own" "$@"
  export REACH_RPC_KEY="$OWN"
  check "$1, live: not without a certificate" refuses "a certificate of your own" "$@"
  mkdir -p tls
  cp "$ROOT/hs/app/reach/embed/rpc/tls-default.key" tls/reach-server.key
  echo other > tls/reach-server.crt
  check "$1, live: not with the development certificate" refuses "a certificate of your own" "$@"
  echo other > tls/reach-server.key
  check "$1, live: with others" accepts 0 "$@"
  unset REACH_RPC_KEY
  project
  export REACH_CONNECTOR_MODE=ETH-devnet
  check "$1, devnet: with the development key and certificate" accepts 2 "$@"
done

# Stands in for curl: keeps its arguments and its input, and answers 200
cat > "$W/bin/curl" <<'E'
#!/bin/sh
echo "$*" > "$W/args"
cat > "$W/input"
printf 200
E
# Stands in for docker, as if the image were there and a container ran
cat > "$W/bin/docker" <<'E'
#!/bin/sh
echo "$*" >> "$W/docker"
echo found
E
cp "$W/bin/docker" "$W/bin/docker-compose"
chmod +x "$W/bin/curl" "$W/bin/docker" "$W/bin/docker-compose"
export PATH="$W/bin:$PATH"

# hides: the script that awaits the server gives curl the key, but not where
# others can see it
hides () {
  launcher rpc-server-await && sh "$W/out" > "$W/printed" 2>&1 \
    && [ "$(cat "$W/input")" = "X-API-Key: $OWN" ] \
    && ! grep -qF "$OWN" "$W/args" "$W/printed" "$W/out"
}
verifies () { hides && ! grep -q -- ' -k ' "$W/args"; }
trusts () { hides && grep -q -- ' -k ' "$W/args"; }
export REACH_RPC_KEY="$OWN" REACH_DEBUG=1
check "rpc-server-await: hides the key, and checks the certificate" verifies
export REACH_RPC_TLS_REJECT_UNVERIFIED=0
check "rpc-server-await: hides the key, and does not check it if told so" trusts
unset REACH_RPC_KEY REACH_DEBUG REACH_RPC_TLS_REJECT_UNVERIFIED

# image TAG: the launcher would run the server of this version
image () {
  launcher rpc-server && grep -qF "image: reachsh/rpc-server:$1" "$W/tmp/docker-compose.yml"
}

# runs ARGS...: the script `reach` gives the command to the launcher in Docker
runs () {
  : > "$W/docker"
  REACH_ALLOW_SU=1 "$ROOT/reach" "$@" > "$W/out" 2>&1 && grep -q '^exec ' "$W/docker"
}

# stops MESSAGE ARGS...: the script `reach` does not
stops () {
  want="$1"
  shift
  ! runs "$@" && grep -qF -- "$want" "$W/out" && ! grep -q '^exec ' "$W/docker"
}

# Images of versions up to STABLE are upstream's
. "$ROOT/VERSION"
upstream="it would run upstream's RPC server"
for REACH_VERSION in "" stable "$MAJOR.$MINOR" "$STABLE" "v$STABLE"; do
  export REACH_VERSION
  v="REACH_VERSION='$REACH_VERSION'"
  export REACH_CONNECTOR_MODE=ETH-devnet
  check "$v: the server of $STABLE" image "$STABLE"
  check "$v, devnet: ./reach runs it" runs rpc-server
  export REACH_CONNECTOR_MODE=ETH-live
  check "$v, live: ./reach does not" stops "$upstream" rpc-server
done
unset REACH_VERSION
check "./reach rpc-run, live: not either" stops "$upstream" rpc-run true
check "./reach, live, with an option first: not either" stops "$upstream" --disable-reporting rpc-server
REACH_DOCKER=0
export REACH_DOCKER
check "./reach, live, with REACH_DOCKER=0: not either" stops "$upstream" rpc-server
unset REACH_DOCKER
check "./reach, live: other commands" runs compile
export REACH_VERSION="$VERSION"
check "REACH_VERSION='$VERSION', live: ./reach runs this fork's server" runs rpc-server
export REACH_CONNECTOR_MODE=ETH-devnet
check "REACH_VERSION='$VERSION': the server of $VERSION" image "$VERSION"
check "./reach update, with an option first: disabled" stops "is disabled" --disable-reporting update

exit "$bad"
