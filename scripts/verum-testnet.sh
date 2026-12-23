#!/bin/sh
# verum-testnet: deploy a verified Verum program to Base Sepolia.
#
# usage: scripts/verum-testnet.sh fund                [--broadcast]
#        scripts/verum-testnet.sh deploy SRC          [--broadcast]
#        scripts/verum-testnet.sh verify SRC ADDRESS  [--broadcast]
#        scripts/verum-testnet.sh wave ADDRESS        [--broadcast]
#
#   fund    bridge 0.01 ETH from Ethereum Sepolia to the same account on Base
#           Sepolia, unless it already holds 0.005 ETH there
#   deploy  verify SRC, deploy it, and compare the code on chain with the build
#   verify  check that ADDRESS runs the code that SRC builds, and publish the
#           generated Solidity on Basescan, which is permanent
#   wave    check that ADDRESS is examples/verum/01-hello, and wave; it answers
#           one wave and then ends
#
# Without --broadcast each step is only simulated, and nothing is sent.
#
# Variables, from the environment or else from .env in the repository root:
#   AA_DEPLOYER_KEY       private key of an account that holds only test funds
#   AA_SEPOLIA_RPC_URL    RPC of *Ethereum* Sepolia; only `fund` uses it
#   BASE_SEPOLIA_RPC_URL  default https://sepolia.base.org
#   ETHERSCAN_API_KEY     only `verify --broadcast` uses it, and it needs no
#                         other key
#
# The keys and the URLs are secrets: they are passed to Foundry through the
# environment, never as arguments, and are removed from what is printed.
#
# Needs `forge`, `cast` and `python3`; `deploy` and `verify` also need `z3`,
# `solc`, and `reachc` from PATH or from `stack exec` in hs/.

set -eu
umask 077

# Foundry settings from the caller could change what is signed, and where:
# FOUNDRY_CHAIN_ID, for one, makes a script believe it is on another chain.
# Foundry ignores the case of these names.
for v in $(env | grep -Eio '^(FOUNDRY|DAPP)_[A-Za-z0-9_]*' || true); do
  unset "$v"
done
# A variable that the caller exported would stay exported when assigned here.
unset KEY SCAN_KEY L1_URL L2_URL url
# These would send the source, and the API key, somewhere else.
unset VERIFIER_URL VERIFIER_API_KEY CHAIN

ROOT=$(cd "$(dirname "$0")/.." && pwd)

usage() {
  sed -n 's/^# \{0,1\}//; 4,7p' "$0" >&2
  exit 1
}

die() {
  echo "verum-testnet: $*" >&2
  exit 1
}

STEP=""
ARG=""
ADDRESS=""
BROADCAST=""
for a in "$@"; do
  case "$a" in
    --broadcast) BROADCAST=--broadcast ;;
    -*) usage ;;
    *)
      if [ -z "$STEP" ]; then
        STEP=$a
      elif [ -z "$ARG" ]; then
        ARG=$a
      elif [ -z "$ADDRESS" ]; then
        ADDRESS=$a
      else
        usage
      fi
      ;;
  esac
done
is_address() {
  printf '%s\n' "$1" | grep -Eq '^0x[0-9a-fA-F]{40}$'
}
case "$STEP" in
  verify) is_address "$ADDRESS" || usage ;;
  *) [ -z "$ADDRESS" ] || usage ;;
esac
case "$STEP" in
  fund) [ -z "$ARG" ] || usage ;;
  deploy | verify)
    case "$ARG" in *.verum) ;; *) usage ;; esac
    [ -f "$ARG" ] || die "no such file: $ARG"
    ;;
  wave) is_address "$ARG" || usage ;;
  *) usage ;;
esac

for tool in forge cast python3; do
  command -v "$tool" >/dev/null 2>&1 || die "required tool not on PATH: $tool"
done

# setting NAME: from the environment, else from .env, which is not executed.
setting() {
  v=$(printenv "$1" || true)
  if [ -z "$v" ] && [ -f "$ROOT/.env" ]; then
    v=$(sed -n "s/^[[:space:]]*\(export[[:space:]]\{1,\}\)\{0,1\}$1=//p" "$ROOT/.env" |
      tail -n 1 | sed "s/[[:space:]]*\$//; s/^\"\(.*\)\"\$/\1/; s/^'\(.*\)'\$/\1/")
  fi
  printf '%s' "$v"
}

url_ok() {
  printf '%s\n' "$2" | grep -Eq '^https?://[^[:space:]"]+$' || die "$1 is missing or is not an http(s) URL"
}

L2_URL=$(setting BASE_SEPOLIA_RPC_URL)
L2_URL=${L2_URL:-https://sepolia.base.org}
url_ok BASE_SEPOLIA_RPC_URL "$L2_URL"
unset BASE_SEPOLIA_RPC_URL
KEY=""
SCAN_KEY=""
if [ "$STEP" != verify ]; then
  KEY=$(setting AA_DEPLOYER_KEY)
  KEY=0x${KEY#0x}
  printf '%s\n' "$KEY" | grep -Eq '^0x[0-9a-fA-F]{64}$' ||
    die "AA_DEPLOYER_KEY is missing or is not 32 bytes of hexadecimal"
elif [ -n "$BROADCAST" ]; then
  SCAN_KEY=$(setting ETHERSCAN_API_KEY)
  printf '%s\n' "$SCAN_KEY" | grep -Eq '^[0-9a-zA-Z]+$' ||
    die "ETHERSCAN_API_KEY is missing or is not letters and digits"
fi
L1_URL=""
if [ "$STEP" = fund ]; then
  L1_URL=$(setting AA_SEPOLIA_RPC_URL)
  url_ok AA_SEPOLIA_RPC_URL "$L1_URL"
fi
# From here on only the commands that need them are given these.
unset AA_DEPLOYER_KEY AA_SEPOLIA_RPC_URL ETHERSCAN_API_KEY

# Foundry writes RPC URLs into its cache, so it works in a private directory.
W=$(mktemp -d "${TMPDIR:-/tmp}/verum-testnet.XXXXXX")
trap 'rm -rf "$W"' EXIT
trap interrupted HUP INT TERM

# The record of what was sent is about to be removed: show it first.
interrupted() {
  trap '' HUP INT TERM
  for f in "$W"/broadcast/Testnet.s.sol/*/run-latest.json; do
    [ ! -f "$f" ] || sent "$(basename "$(dirname "$f")")" || true
  done
  die "interrupted"
}

redact() {
  SECRET=$KEY SCAN_SECRET=$SCAN_KEY python3 -c '
import os, re, sys
key = os.environ["SECRET"][2:]
scan = os.environ["SCAN_SECRET"]
text = sys.stdin.read()
if key:
    text = re.sub(r"(?i)(0x)?" + key, "<key>", text).replace(str(int(key, 16)), "<key>")
if scan:
    text = text.replace(scan, "<key>")
print(re.sub(r"(https?|wss?)://\S+", "<url>", text), end="")'
}

# rpc URL CAST-ARGS...: a read-only question for a chain.
rpc() {
  url=$1
  shift
  if ! ETH_RPC_URL=$url cast "$@" 2>"$W/rpc.err"; then
    redact <"$W/rpc.err" >&2
    echo "verum-testnet: the RPC failed on: cast $1" >&2
    return 1
  fi
}

# script CONTRACT ENDPOINT [FLAGS...]: run a contract of Testnet.s.sol, with
# its output in $W/log.
script() {
  c=$1
  e=$2
  shift 2
  (cd "$W" && AA_DEPLOYER_KEY=$KEY VERUM_APP=$ARG L1_URL=${L1_URL:-unused} L2_URL=$L2_URL \
    forge script "script/Testnet.s.sol:$c" --rpc-url "$e" "$@" >"$W/log" 2>&1)
}

show_errors() {
  if grep -q 'rror' "$W/log"; then
    grep -A 12 'rror' "$W/log" | redact >&2
  else
    tail -n 20 "$W/log" | redact >&2
  fi
}

# sent CHAIN: "ADDRESS HASH BLOCK GAS" of the one transaction sent, if it
# succeeded. Otherwise fails, with the hash if there is one.
sent() {
  python3 - "$W/broadcast/Testnet.s.sol/$1/run-latest.json" <<'PY'
import json, sys
try:
    run = json.load(open(sys.argv[1]))
except (OSError, ValueError):
    sys.exit("verum-testnet: no transaction was recorded")
hashes = [t.get("hash") for t in run["transactions"]]
receipts = run["receipts"]
if len(hashes) != 1 or len(receipts) != 1 or int(receipts[0]["status"], 16) != 1:
    sys.exit("verum-testnet: not confirmed; look up the transaction before trying again: %s" % hashes)
r = receipts[0]
print(r.get("contractAddress"), r["transactionHash"], int(r["blockNumber"], 16), int(r["gasUsed"], 16))
PY
}

# sign CONTRACT ENDPOINT CHAIN: simulate; with --broadcast also send, and put
# what `sent` says in $SENT.
sign() {
  # The scripts check the chain too, but Foundry can be configured to tell
  # them something else. This asks the RPC.
  if [ "$2" = ethereum_sepolia ]; then url=$L1_URL; else url=$L2_URL; fi
  id=$(rpc "$url" chain-id)
  [ "$id" = "$3" ] || die "wrong chain: $STEP needs chain $3, and the RPC is for $id"
  [ -z "$BROADCAST" ] ||
    echo "$STEP: sending from $SIGNER; if this is interrupted, look at that account before trying again"
  # shellcheck disable=SC2086 # empty, or one flag
  if ! script "$1" "$2" $BROADCAST; then
    show_errors
    [ ! -f "$W/broadcast/Testnet.s.sol/$3/run-latest.json" ] || sent "$3" >/dev/null || true
    die "$STEP failed"
  fi
  if [ -z "$BROADCAST" ]; then
    echo "$STEP: simulated only, nothing was sent; add --broadcast to send it"
    exit 0
  fi
  SENT=$(sent "$3")
}

# A transaction that is still pending may be an earlier run of this step.
nothing_pending() {
  latest=$(rpc "$1" nonce "$SIGNER" --block latest)
  pending=$(rpc "$1" nonce "$SIGNER" --block pending)
  [ "$latest" = "$pending" ] || die "$SIGNER has a pending transaction; wait for it before trying again"
}

# The runtime code of the contract that was built.
built_code() {
  python3 -c 'import json, sys; print(json.load(open(sys.argv[1]))["deployedBytecode"]["object"])' \
    "$W/out/app.sol/ReachContract.json"
}

mkdir -p "$W/src" "$W/script"
cp "$ROOT/examples/verum/foundry-test/script/Testnet.s.sol" "$W/script/"
cat >"$W/foundry.toml" <<EOT
[profile.default]
src = "src"
script = "script"
out = "out"
cache_path = "cache"
broadcast = "broadcast"
solc = "$(sed -n 's/^SOLC_VERSION=//p' "$ROOT/DEPS")"
evm_version = "paris"
via_ir = true
optimizer = true
fs_permissions = [{ access = "read", path = "./out" }]

[rpc_endpoints]
ethereum_sepolia = "\${L1_URL}"
base_sepolia = "\${L2_URL}"
EOT

if [ "$STEP" = deploy ] || [ "$STEP" = verify ]; then
  if ! command -v "${REACHC:-reachc}" >/dev/null 2>&1; then
    REACHC=$(cd "$ROOT/hs" && stack exec -- which reachc)
    export REACHC
  fi
  "$ROOT/scripts/reach-sol" -o "$W/build" "$ARG" || die "$ARG did not verify; nothing was sent"
  THEOREMS=$(python3 - "$W/build" <<'PY'
import glob, json, sys

def one(pattern):
    found = glob.glob(sys.argv[1] + "/" + pattern)
    if len(found) != 1:
        sys.exit("verum-testnet: expected one app and no companion contracts, found %d %s files" % (len(found), pattern))
    return found[0]

one("*.sol")
v = json.load(open(one("*.verify.json")))
if not (v["vr_verified"] and v["vr_verifyArithmetic"] and v["vr_theoremCount"] > 0 and not v["vr_assumptions"]):
    sys.exit("verum-testnet: verify.json does not say that everything was proved without assumptions")
ctor = [x["inputs"] for x in json.load(open(one("*.abi.json"))) if x["type"] == "constructor"]
if [[c["type"] for c in i.get("components", [])] for i in (ctor or [[]])[0]] != [["uint256"]]:
    sys.exit("verum-testnet: the first step publishes values or the constructor is unusual; only programs that publish nothing at deployment are supported")
print(v["vr_theoremCount"])
PY
  )
  mv "$W"/build/*.sol "$W/src/app.sol"
fi

(cd "$W" && forge build >"$W/log" 2>&1) || { show_errors; die "forge could not build the contracts"; }

if [ "$STEP" = verify ]; then
  id=$(rpc "$L2_URL" chain-id)
  [ "$id" = 84532 ] || die "wrong chain: verify needs chain 84532, and the RPC is for $id"
  got=$(rpc "$L2_URL" code "$ADDRESS")
  [ "$got" != 0x ] || die "there is no contract at $ADDRESS"
  want=$(built_code)
  # The code ends with a hash of the source, so this compares the source too.
  [ "$got" = "$want" ] || die "the code at $ADDRESS is not the code that $ARG builds; nothing was published"
  echo "verify: $ADDRESS runs the code that $ARG builds, $THEOREMS theorems proved"
  if [ -z "$BROADCAST" ]; then
    echo "verify: nothing was published; add --broadcast to publish the generated Solidity, permanently"
    exit 0
  fi
  # The argument is the constructor's time, as in Testnet.s.sol.
  if (cd "$W" && ETHERSCAN_API_KEY=$SCAN_KEY L1_URL=unused L2_URL=unused \
    forge verify-contract --chain 84532 --verifier etherscan --watch \
    --constructor-args "0x$(printf '%064d' 0)" "$ADDRESS" src/app.sol:ReachContract >"$W/log" 2>&1) &&
    grep -Eq 'successfully verified|already verified' "$W/log"; then
    echo "verify: the source is published: https://sepolia.basescan.org/address/$ADDRESS#code"
    exit 0
  fi
  tail -n 20 "$W/log" | redact >&2
  die "Basescan did not confirm the source; it may still be in its queue, and it is safe to run this again"
fi

# --offline does not apply to scripts: with no --rpc-url this one runs locally.
SIGNER=$(cd "$W" && AA_DEPLOYER_KEY=$KEY L1_URL=unused L2_URL=unused \
  forge script script/Testnet.s.sol:Signer 2>/dev/null |
  sed -n 's/^ *signer: address \(0x[0-9a-fA-F]\{40\}\)$/\1/p')
[ -n "$SIGNER" ] || die "could not derive the account of AA_DEPLOYER_KEY"

case "$STEP" in
  fund)
    before=$(rpc "$L2_URL" balance "$SIGNER")
    if python3 -c 'import sys; sys.exit(int(sys.argv[1]) < 5 * 10**15)' "$before"; then
      echo "fund: $SIGNER is already funded on Base Sepolia"
      exit 0
    fi
    nothing_pending "$L1_URL"
    sign Fund ethereum_sepolia 11155111
    # shellcheck disable=SC2086 # four words
    set -- $SENT
    echo "fund: sent 0.01 ETH to the bridge: https://sepolia.etherscan.io/tx/$2"
    echo "fund: waiting for the deposit on Base Sepolia (up to 10 minutes)"
    n=0
    while [ "$n" -lt 60 ]; do
      # A failed poll is not a failed deposit.
      now=$(rpc "$L2_URL" balance "$SIGNER") || now=$before
      if [ "$now" != "$before" ]; then
        echo "fund: $SIGNER now holds $now wei on Base Sepolia"
        exit 0
      fi
      sleep 10
      n=$((n + 1))
    done
    die "the deposit is still in flight; do not run fund again until it arrives"
    ;;

  deploy)
    balance=$(rpc "$L2_URL" balance "$SIGNER")
    [ "$balance" != 0 ] ||
      die "$SIGNER has no ETH on Base Sepolia; see: scripts/verum-testnet.sh fund"
    nothing_pending "$L2_URL"
    sign Deploy base_sepolia 84532
    # shellcheck disable=SC2086 # four words
    set -- $SENT
    echo "deploy: transaction $2 succeeded; checking the code on chain"
    want=$(built_code)
    n=0
    # A public RPC may answer from a node that is a few blocks behind.
    while :; do
      got=$(rpc "$L2_URL" code "$1") || got=""
      case "$got" in "" | 0x) ;; *) break ;; esac
      n=$((n + 1))
      [ "$n" -lt 10 ] || die "deployed at $1, but its code could not be read; do not deploy again, check that address"
      sleep 2
    done
    [ "$got" = "$want" ] || die "the code at $1 is not the code that was built"
    echo "deploy: $ARG, $THEOREMS theorems proved"
    echo "  address      $1"
    echo "  transaction  $2"
    echo "  block        $3"
    echo "  gas used     $4"
    echo "  explorer     https://sepolia.basescan.org/address/$1"
    ;;

  wave)
    nothing_pending "$L2_URL"
    sign Wave base_sepolia 84532
    # shellcheck disable=SC2086 # four words
    set -- $SENT
    echo "wave: greeting \"Hello, Verum\", answer 42"
    echo "  transaction  $2"
    echo "  block        $3"
    echo "  gas used     $4"
    echo "  explorer     https://sepolia.basescan.org/tx/$2"
    ;;
esac
