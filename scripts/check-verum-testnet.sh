#!/bin/sh
# check-verum-testnet: test scripts/verum-testnet.sh on local chains.
#
# usage: scripts/check-verum-testnet.sh
#
# Basescan is replaced by a stand-in, so nothing is published.
#
# Deploys examples/verum/01-hello to Anvil, and tries what the driver must
# refuse. Uses Anvil's public development key and no public network. Each
# group of tests has its own chain, and the groups run at the same time.
#
# Needs what verum-testnet.sh needs; skipped, with a notice, without Foundry.

set -eu

if ! command -v forge >/dev/null 2>&1 || ! command -v anvil >/dev/null 2>&1; then
  echo "Foundry not installed; skipping the testnet driver's tests"
  exit 0
fi

REPO=$(cd "$(dirname "$0")/.." && pwd)
if command -v reachc >/dev/null 2>&1; then
  REACHC=$(command -v reachc)
else
  REACHC=$(cd "$REPO/hs" && stack exec -- which reachc)
fi
export REACHC

T=$(mktemp -d)
ANVILS=""
cleanup() {
  # shellcheck disable=SC2086 # a list
  [ -z "$ANVILS" ] || kill $ANVILS 2>/dev/null || true
  rm -rf "$T"
}
trap cleanup EXIT
trap 'exit 1' HUP INT TERM

# The driver reads .env from its repository root, which may hold a real key.
# Run a copy of it from a root that has only a test .env.
ROOT="$T/a root"
mkdir -p "$ROOT/scripts" "$T/tmp"
cp "$REPO/scripts/verum-testnet.sh" "$REPO/scripts/reach-sol" "$ROOT/scripts/"
cp "$REPO/DEPS" "$ROOT/"
ln -s "$REPO/examples" "$ROOT/examples"
unset AA_DEPLOYER_KEY AA_SEPOLIA_RPC_URL BASE_SEPOLIA_RPC_URL ETHERSCAN_API_KEY
export TMPDIR="$T/tmp"

# Anvil's first development account; its key is public.
HEX=ac0974bec39a17e36ba4a6b4d238ff944bacb478cbed5efcae784d7bf4f2ff80
DEV=0xf39Fd6e51aad88F6F4ce6aB8827279cffFb92266
TOKEN=rpc-token-$(python3 -c 'import secrets; print(secrets.token_hex(8))')
HELLO=$REPO/examples/verum/01-hello

# shellcheck disable=SC2046 # seven ports
set -- $(python3 -c '
import socket
ss = [socket.socket() for _ in range(7)]
for s in ss: s.bind(("127.0.0.1", 0))
print(*[s.getsockname()[1] for s in ss])')
MAIN="http://127.0.0.1:$1/?key=$TOKEN"
WRONG="http://127.0.0.1:$2"
POOR="http://127.0.0.1:$3"
STUCK="http://127.0.0.1:$4"
L1="http://127.0.0.1:$5"
L2="http://127.0.0.1:$6"
SCANNED="http://127.0.0.1:$7/?key=$TOKEN"
anvil --silent --port "$1" --chain-id 84532 &
ANVILS="$ANVILS $!"
anvil --silent --port "$2" --chain-id 11155111 &
ANVILS="$ANVILS $!"
anvil --silent --port "$3" --chain-id 84532 --balance 0 &
ANVILS="$ANVILS $!"
anvil --silent --port "$4" --chain-id 84532 --no-mining &
ANVILS="$ANVILS $!"
anvil --silent --port "$5" --chain-id 11155111 &
ANVILS="$ANVILS $!"
anvil --silent --port "$6" --chain-id 84532 --balance 0 &
ANVILS="$ANVILS $!"
anvil --silent --port "$7" --chain-id 84532 &
ANVILS="$ANVILS $!"
for u in "$MAIN" "$WRONG" "$POOR" "$STUCK" "$L1" "$L2" "$SCANNED"; do
  n=0
  until cast chain-id --rpc-url "$u" >/dev/null 2>&1; do
    n=$((n + 1))
    [ "$n" -lt 60 ] || { echo "anvil did not start" >&2; exit 1; }
    sleep 0.5
  done
done

# Stands in for the bridge, and for a contract that is not Hello.
cat >"$T/Mock.sol" <<'EOT'
// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.26;
contract Mock {
    address public to;
    uint256 public value;
    address public constant OTHER_BRIDGE = 0x4200000000000000000000000000000000000010;
    bytes12 public constant Hello_greeting = "Hello, Other";
    function Guest_wave() external payable returns (uint256) { return 42; }
    function bridgeETHTo(address t, uint32, bytes calldata) external payable { to = t; value += msg.value; }
}
EOT
MOCK=0x$(solc --evm-version paris --bin-runtime "$T/Mock.sol" 2>/dev/null | tail -n 1)
BRIDGE=0xfd0Bf71F60660E2f608ed56e1659C450eB113120
SOMEWHERE=0x000000000000000000000000000000000000bEEF

ok() { echo "ok   $1"; }
bad() {
  echo "FAIL $1"
  [ ! -f "$2" ] || sed 's/^/     | /' "$2"
  touch "$T/failed"
}
nonce() { cast nonce "$DEV" --block pending --rpc-url "$1"; }

# drive LOG URL ARGS...: run the driver as the development account.
drive() {
  log=$1
  url=$2
  shift 2
  AA_DEPLOYER_KEY=0x$HEX BASE_SEPOLIA_RPC_URL=$url "$ROOT/scripts/verum-testnet.sh" "$@" >"$log" 2>&1
}

# refused NAME URL PATTERN ARGS...: exits nonzero, says why, sends nothing.
refused() {
  name=$1
  url=$2
  pattern=$3
  shift 3
  log="$T/$(echo "$name" | tr -c 'a-zA-Z0-9\n' _).log"
  before=$(nonce "$url")
  if drive "$log" "$url" "$@"; then
    bad "$name: was accepted" "$log"
  elif ! grep -q "$pattern" "$log"; then
    bad "$name: refused for another reason" "$log"
  elif [ "$(nonce "$url")" != "$before" ]; then
    bad "$name: sent a transaction" "$log"
  else
    ok "$name"
  fi
}

# shims DIR: put in DIR/shim a stand-in for every tool the driver runs. They
# record arguments, and the environment of tools that need no secret, and keep
# a copy of Foundry's working directory, to search all of them for secrets.
shims() {
  mkdir -p "$1/shim" "$1/kept"
  for tool in cast forge grep mktemp python3 sed solc tail z3; do
    real=$(command -v "$tool")
    cat >"$1/shim/$tool" <<EOT
#!/bin/sh
printf '%s\n' "$tool \$*" >>"$1/args"
case $tool in
  sed | solc | z3) env >>"$1/child-env" ;;
  python3) env | grep -v '^SECRET=\|^SCAN_SECRET=' >>"$1/child-env" ;;
esac
# Stands in for Basescan: never run the real thing.
if [ "$tool \$1" = "forge verify-contract" ]; then
  env | grep '^ETHERSCAN_API_KEY=\|^VERIFIER' >"$1/scan-env"
  cat "$1/scan-reply"
  exit 0
fi
"$real" "\$@"
status=\$?
[ $tool != forge ] || for d in cache broadcast out; do
  [ ! -d \$d ] || cp -R \$d "$1/kept/\$\$-\$d"
done
exit \$status
EOT
    chmod +x "$1/shim/$tool"
  done
}

group_main() {
  shims "$T"
  mkdir -p "$T/with space"
  cp "$HELLO/index.verum" "$T/with space/index.verum"

  # Settings from .env: quoted, exported, and no 0x.
  cat >"$ROOT/.env" <<EOT
export AA_DEPLOYER_KEY="$HEX"
BASE_SEPOLIA_RPC_URL='$MAIN'
\$(touch "$T/env-was-executed")
EOT
  log="$T/dry.log"
  before=$(nonce "$MAIN")
  if PATH="$T/shim:$PATH" "$ROOT/scripts/verum-testnet.sh" deploy "$T/with space/index.verum" >"$log" 2>&1 &&
    grep -q 'simulated only' "$log" && [ "$(nonce "$MAIN")" = "$before" ] && [ ! -e "$T/env-was-executed" ]; then
    ok "a dry run, configured from .env, sends nothing"
  else
    bad "a dry run, configured from .env, sends nothing" "$log"
  fi

  log="$T/deploy.log"
  # The caller's own KEY, L2_URL and url are exported, so assigning to them
  # would show the secrets to every tool. The Foundry settings would hide what
  # was sent, and leave files elsewhere.
  if KEY=x L2_URL=x url=x foundry_broadcast="$T/elsewhere" FOUNDRY_CACHE_PATH="$T/elsewhere" PATH="$T/shim:$PATH" drive "$log" "$MAIN" deploy "$T/with space/index.verum" --broadcast &&
    grep -q '5 theorems proved' "$log" && [ ! -e "$T/elsewhere" ]; then
    ok "deploys Hello"
  else
    bad "deploys Hello" "$log"
  fi
  app=$(sed -n 's/^  address  *//p' "$log")
  [ -n "$app" ] || return 0

  refused "wave: an address with no code" "$MAIN" "no contract at this address" \
    wave 0x000000000000000000000000000000000000dEaD --broadcast
  cast rpc anvil_setCode "$SOMEWHERE" "$MOCK" --rpc-url "$MAIN" >/dev/null
  refused "wave: a contract with another greeting" "$MAIN" "is not examples/verum/01-hello" \
    wave "$SOMEWHERE" --broadcast
  log="$T/wave.log"
  if PATH="$T/shim:$PATH" drive "$log" "$MAIN" wave "$app" --broadcast && grep -q 'answer 42' "$log"; then
    ok "Hello answers a wave"
  else
    bad "Hello answers a wave" "$log"
  fi
  refused "wave: a second one" "$MAIN" "ReachError" wave "$app" --broadcast

  log="$T/fund.log"
  # L1 is this same chain, so that anything sent would show in the nonce.
  before=$(nonce "$MAIN")
  if AA_SEPOLIA_RPC_URL=$MAIN drive "$log" "$MAIN" fund --broadcast && grep -q 'already funded' "$log" &&
    [ "$(nonce "$MAIN")" = "$before" ]; then
    ok "fund: does nothing for a funded account"
  else
    bad "fund: does nothing for a funded account" "$log"
  fi

  # The searches must be able to find something, or their silence means nothing.
  if ! grep -q '^forge script' "$T/args" || ! grep -q '^cast code' "$T/args" || ! grep -rq "$TOKEN" "$T/kept" ||
    ! grep -q '^PATH=' "$T/child-env"; then
    bad "secrets: nothing was recorded" /dev/null
  elif grep -riqF "$HEX" "$T/kept" "$T/args" "$T/dry.log" "$T/deploy.log" "$T/wave.log" "$T/fund.log"; then
    bad "secrets: the key was written or was an argument" /dev/null
  elif grep -qiF -e "$HEX" -e "$TOKEN" "$T/child-env"; then
    bad "secrets: a tool that needs neither was given the key or the RPC URL" /dev/null
  elif grep -qF "$TOKEN" "$T/args" "$T/dry.log" "$T/deploy.log" "$T/wave.log" "$T/fund.log"; then
    bad "secrets: the RPC URL was printed or was an argument" /dev/null
  else
    ok "secrets: neither the key nor the RPC URL is an argument or printed"
  fi
}

group_verify() {
  # A root with no .env and no private key: `verify` needs none.
  V="$T/verify root"
  mkdir -p "$V/scripts"
  cp "$ROOT/scripts/verum-testnet.sh" "$ROOT/scripts/reach-sol" "$V/scripts/"
  cp "$REPO/DEPS" "$V/"
  ln -s "$REPO/examples" "$V/examples"
  shims "$V"
  src=$HELLO/index.verum
  url=$SCANNED
  drive "$V/deploy.log" "$url" deploy "$src" --broadcast || cat "$V/deploy.log"
  app=$(sed -n 's/^  address  *//p' "$V/deploy.log")
  cast rpc anvil_setCode "$SOMEWHERE" "$MOCK" --rpc-url "$url" >/dev/null
  SCAN=scankey$(python3 -c 'import secrets; print(secrets.token_hex(8))')
  scan() {
    log=$1
    shift
    rm -f "$V/scan-env"
    BASE_SEPOLIA_RPC_URL=$url VERIFIER_URL=http://elsewhere.invalid VERIFIER_API_KEY=x PATH="$V/shim:$PATH" \
      "$V/scripts/verum-testnet.sh" verify "$@" >"$log" 2>&1
  }
  # unpublished NAME PATTERN ARGS...: refused, and Basescan is not asked.
  unpublished() {
    name=$1
    pattern=$2
    shift 2
    if scan "$V/scan-no.log" "$@" || ! grep -q "$pattern" "$V/scan-no.log" || [ -e "$V/scan-env" ]; then
      bad "verify: $name" "$V/scan-no.log"
    else
      ok "verify: $name"
    fi
  }
  echo "Contract successfully verified" >"$V/scan-reply"
  if scan "$V/scan-dry.log" "$src" "$app" && grep -q 'nothing was published' "$V/scan-dry.log" && [ ! -e "$V/scan-env" ]; then
    ok "verify: publishes nothing without --broadcast"
  else
    bad "verify: publishes nothing without --broadcast" "$V/scan-dry.log"
  fi
  unpublished "needs an API key" "ETHERSCAN_API_KEY is missing" "$src" "$app" --broadcast
  export ETHERSCAN_API_KEY="$SCAN"
  unpublished "refuses an address with no code" "there is no contract" \
    "$src" 0x000000000000000000000000000000000000dEaD --broadcast
  unpublished "refuses a contract that runs other code" "is not the code" "$src" "$SOMEWHERE" --broadcast
  unpublished "refuses a program that is rejected" "did not verify" "$HELLO/rejected-type.verum" "$app" --broadcast
  url=$WRONG
  unpublished "refuses another chain" "needs chain 84532" "$src" "$app" --broadcast
  url=$SCANNED
  if scan "$V/scan-yes.log" "$src" "$app" --broadcast && grep -q 'is published' "$V/scan-yes.log" &&
    [ "$(cat "$V/scan-env")" = "ETHERSCAN_API_KEY=$SCAN" ] &&
    grep '^forge verify-contract' "$V/args" | grep -q -- "--chain 84532 .* $app "; then
    ok "verify: publishes a contract that matches, to Basescan only"
  else
    bad "verify: publishes a contract that matches, to Basescan only" "$V/scan-yes.log"
  fi
  echo "Details: Pending in queue, key $SCAN" >"$V/scan-reply"
  if scan "$V/scan-queue.log" "$src" "$app" --broadcast || ! grep -q 'did not confirm' "$V/scan-queue.log"; then
    bad "verify: an unconfirmed answer is not a success" "$V/scan-queue.log"
  else
    ok "verify: an unconfirmed answer is not a success"
  fi
  if grep -qF "$SCAN" "$V/args" "$V/child-env" "$V"/scan-*.log; then
    bad "verify: the API key was printed, an argument, or given to other tools" /dev/null
  else
    ok "verify: the API key is not printed, an argument, or given to other tools"
  fi
}

group_wrong_chain() {
  refused "deploy: on Ethereum Sepolia" "$WRONG" "needs chain 84532" deploy "$HELLO/index.verum" --broadcast
  refused "wave: on Ethereum Sepolia" "$WRONG" "needs chain 84532" wave "$SOMEWHERE" --broadcast
  # The driver's own check hides the one in the scripts, so run them directly.
  mkdir -p "$T/direct"
  cp "$REPO/examples/verum/foundry-test/script/Testnet.s.sol" "$T/direct/"
  for spec in "Deploy $WRONG" "Wave $WRONG" "Fund $POOR"; do
    c=${spec% *}
    log="$T/direct-$c.log"
    if (cd "$T/direct" && AA_DEPLOYER_KEY=0x$HEX VERUM_APP=$SOMEWHERE forge script --root . \
      --use "$(command -v solc)" "Testnet.s.sol:$c" --rpc-url "${spec#* }" --broadcast) >"$log" 2>&1 ||
      ! grep -q 'wrong chain: this step needs' "$log"; then
      bad "$c: the script itself refuses the wrong chain" "$log"
    else
      ok "$c: the script itself refuses the wrong chain"
    fi
  done
  # Makes Foundry report the chain that the scripts want.
  FOUNDRY_CHAIN_ID=84532
  export FOUNDRY_CHAIN_ID
  refused "deploy: on Ethereum Sepolia, with FOUNDRY_CHAIN_ID" "$WRONG" "needs chain 84532" \
    deploy "$HELLO/index.verum" --broadcast
}

group_fund() {
  cast rpc anvil_setCode "$BRIDGE" "$MOCK" --rpc-url "$L1" >/dev/null
  log="$T/bridge.log"
  AA_SEPOLIA_RPC_URL=$L1 drive "$log" "$L2" fund --broadcast &
  fund=$!
  # Once the bridge has been paid, stand in for the deposit's arrival.
  n=0
  while [ "$(cast balance "$BRIDGE" --rpc-url "$L1")" = 0 ] && [ "$n" -lt 60 ]; do
    n=$((n + 1))
    sleep 0.5
  done
  cast rpc anvil_setBalance "$DEV" 0x2386f26fc10000 --rpc-url "$L2" >/dev/null
  if wait "$fund" && [ "$(cast balance "$BRIDGE" --rpc-url "$L1")" = 10000000000000000 ] &&
    [ "$(cast call "$BRIDGE" 'to()(address)' --rpc-url "$L1")" = "$DEV" ] && [ "$(nonce "$L1")" = 1 ]; then
    ok "fund: sends 0.01 ETH, once, to the signer through the bridge"
  else
    bad "fund: sends 0.01 ETH, once, to the signer through the bridge" "$log"
  fi
}

group_poor() {
  refused "deploy: an account with no ETH" "$POOR" "no ETH on Base Sepolia" deploy "$HELLO/index.verum" --broadcast
  AA_SEPOLIA_RPC_URL=$POOR
  export AA_SEPOLIA_RPC_URL
  refused "fund: on Base Sepolia" "$POOR" "needs chain 11155111" fund --broadcast
}

group_stuck() {
  cast send --async --rpc-url "$STUCK" --unlocked --from "$DEV" "$DEV" --value 1 >/dev/null
  refused "deploy: while a transaction is pending" "$STUCK" "pending transaction" deploy "$HELLO/index.verum" --broadcast
}

group_programs() {
  mkdir -p "$T/stale/build"
  cp "$HELLO/rejected-type.verum" "$T/stale/index.verum"
  echo "contract ReachContract { constructor(uint256) {} }" >"$T/stale/build/index.main.sol"
  refused "deploy: a rejected program with an old build" "$WRONG" "did not verify" deploy "$T/stale/index.verum" --broadcast
  refused "deploy: a program that publishes at deployment" "$WRONG" "publishes values" \
    deploy "$REPO/examples/verum/08-escrow/index.verum" --broadcast
}

group_settings() {
  # A root with no .env, so that nothing is filled in.
  mkdir -p "$T/bare/scripts"
  cp "$ROOT/scripts/verum-testnet.sh" "$T/bare/scripts/"
  long=0x$(printf '%066d' 7)
  for k in "" 0x1234 "$long"; do
    log="$T/key.log"
    if AA_DEPLOYER_KEY=$k BASE_SEPOLIA_RPC_URL=$WRONG "$T/bare/scripts/verum-testnet.sh" \
      deploy "$HELLO/index.verum" --broadcast >"$log" 2>&1; then
      bad "settings: a bad key was accepted" "$log"
    elif ! grep -q 'AA_DEPLOYER_KEY is missing' "$log" || { [ -n "$k" ] && grep -qF "$k" "$log"; }; then
      bad "settings: a bad key is named and not printed" "$log"
    else
      ok "settings: a key of ${#k} characters is refused"
    fi
  done
  log="$T/url.log"
  if AA_DEPLOYER_KEY=$HEX "$T/bare/scripts/verum-testnet.sh" fund --broadcast >"$log" 2>&1 ||
    ! grep -q 'AA_SEPOLIA_RPC_URL is missing' "$log"; then
    bad "settings: fund needs AA_SEPOLIA_RPC_URL" "$log"
  else
    ok "settings: fund needs AA_SEPOLIA_RPC_URL"
  fi
}

# A chain that returns other code than was built. This one does send.
group_other_code() {
  real=$(command -v cast)
  mkdir -p "$T/liar"
  cat >"$T/liar/cast" <<EOT
#!/bin/sh
if [ "\$1" = code ]; then "$real" "\$@" | sed 's/.\$/x/'; else exec "$real" "\$@"; fi
EOT
  chmod +x "$T/liar/cast"
  log="$T/liar.log"
  cast rpc anvil_setBalance "$DEV" 0xde0b6b3a7640000 --rpc-url "$POOR" >/dev/null
  if PATH="$T/liar:$PATH" drive "$log" "$POOR" deploy "$HELLO/index.verum" --broadcast ||
    ! grep -q 'not the code that was built' "$log" || grep -q 'explorer' "$log"; then
    bad "deploy: other code on chain is not a success" "$log"
  else
    ok "deploy: other code on chain is not a success"
  fi
}

# A group that stops early has failed. `set -e` has no effect in a command
# that is tested directly, so the status is read afterwards.
run() {
  set +e
  (
    set -e
    "$@"
  )
  status=$?
  set -e
  [ "$status" = 0 ] || bad "$1 stopped early" /dev/null
}
run group_main &
P="$!"
run group_wrong_chain &
P="$P $!"
(run group_poor; run group_other_code) &
P="$P $!"
run group_verify &
P="$P $!"
run group_fund &
P="$P $!"
run group_stuck &
P="$P $!"
run group_settings &
P="$P $!"
# shellcheck disable=SC2086 # a list
wait $P
# Shares a chain with group_wrong_chain, whose nonces it would confuse if it
# failed to refuse.
run group_programs

[ -z "$(ls -A "$T/tmp")" ] || bad "the driver left files in TMPDIR" /dev/null
[ ! -e "$T/failed" ] || { echo "the testnet driver did not behave as expected" >&2; exit 1; }
