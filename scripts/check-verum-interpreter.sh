#!/bin/sh
# check-verum-interpreter: compare emitted contracts with the reference
# interpreter of Verum (hs/app/verum-interp), on random calls.
#
# usage: scripts/check-verum-interpreter.sh [--self-test] [OUTDIR]
#
# Each program must verify under `reachc --sol`. The interpreter runs the
# source, without the compiler's lowering, and chooses calls. The emitted
# contract must then accept and refuse the same calls, give the same answers,
# make the same payments, hold the same amount and show the same state.
#
# A difference names the sequence and lists its calls. SEED (1), SEQUENCES
# (150 for each program), CALLS (16 in each sequence) and PROGRAMS (names,
# below) override what is run. The same SEED makes the same calls.
#
# --self-test checks this check instead: calls that were tampered with, no
# calls, and programs that must be refused before any call, must all fail.
#
# Uses `reachc` and `verum-interp` from PATH, or from `stack` in hs/. Needs
# `z3`, `solc`, `python3` and `forge`.

set -eu

ROOT=$(cd "$(dirname "$0")/.." && pwd)

# tool NAME: where it is; the interpreter is built if need be.
tool() {
  if command -v "$1" >/dev/null 2>&1; then
    command -v "$1"
  else
    (cd "$ROOT/hs" && stack build --fast "reach:exe:$1" >&2 && stack exec -- which "$1")
  fi
}
REACHC=$(tool reachc)
INTERP=$(tool verum-interp)
command -v forge >/dev/null 2>&1 || {
  echo "check-verum-interpreter: forge is not installed, so nothing can be compared" >&2
  exit 1
}
export REACHC INTERP
export SEED="${SEED:-1}" SEQUENCES="${SEQUENCES:-150}" CALLS="${CALLS:-16}"

# The programs that the interpreter supports: what it is called, and where.
ALL="
operations:foundry-test/operations
02-calculator:02-calculator/index
03-health:03-health/index
04-inventory:04-inventory/index
10-multisig-treasury:10-multisig-treasury/index
11-village-granary:11-village-granary/index
merchant-treasury:merchant-treasury/index
"

SELF_TEST=""
if [ "${1:-}" = "--self-test" ]; then
  SELF_TEST=1
  PROGRAMS=operations
  shift
fi

if [ "$#" -gt 0 ]; then
  mkdir -p "$1"
  OUT=$(cd "$1" && pwd)
else
  OUT=$(mktemp -d)
  trap 'rm -rf "$OUT"' EXIT
fi
export OUT
W="$OUT/foundry"
export W
rm -rf "$W"
mkdir -p "$W/src" "$W/test" "$W/calls" "$OUT/logs"
cd "$ROOT/examples/verum"
cp foundry-test/replay/Replay.sol "$W/test/Replay.sol"

chosen=""
for name in ${PROGRAMS:-$(for p in $ALL; do echo "${p%%:*}"; done)}; do
  found=""
  for p in $ALL; do
    [ "${p%%:*}" = "$name" ] && found="$p"
  done
  [ -n "$found" ] || {
    echo "check-verum-interpreter: no program is called $name" >&2
    exit 2
  }
  chosen="$chosen $found"
done

# The calls and the contract of each program, 6 at a time.
# shellcheck disable=SC2016,SC2086 # expanded by the inner shell; split on purpose
printf '%s\n' $chosen | xargs -P "${JOBS:-6}" -I{} sh -c '
  name=${1%%:*}
  f=${1#*:}
  log="$OUT/logs/$name"
  o="$OUT/programs/$name"
  mkdir -p "$o"
  "$REACHC" --disable-reporting --sol --dir-dot-reach "$o/.reach" -o "$o" "$f.verum" >"$log.reachc" 2>&1 || {
    echo "FAIL $name: the compiler refuses it"
    tail -5 "$log.reachc"
    exit 1
  }
  "$INTERP" "$SEED" "$SEQUENCES" "$CALLS" "$f.verum" >"$W/calls/$name.jsonl" 2>"$log.interp" || {
    echo "FAIL $name: the interpreter"
    cat "$log.interp"
    exit 1
  }
  cp "$o/$(basename "$f").main.sol" "$W/src/$name.sol"
  echo "ok   $name: verified; $SEQUENCES sequences"
  cat "$log.interp"
' sh {}

# replay N CONTRACT CALLS: a test of CONTRACT with the calls in calls/CALLS.jsonl
replay() {
  cat >"$W/test/Program$1.t.sol" <<EOF
pragma solidity ^0.8.26;
import "./Replay.sol";
contract Program$1 is Replay {
    function name() internal pure override returns (string memory) { return "$2"; }
    function calls() internal pure override returns (string memory) { return "$3"; }
    function expected() internal pure override returns (uint256) { return $SEQUENCES; }
}
EOF
}

i=0
for p in $chosen; do
  i=$((i + 1))
  replay "$i" "${p%%:*}" "${p%%:*}"
done
cat >"$W/foundry.toml" <<'EOF'
[profile.default]
src = "src"
test = "test"
out = "out"
evm_version = "paris"
via_ir = true
optimizer = true
gas_limit = "18446744073709551615"
memory_limit = 1073741824
fs_permissions = [{ access = "read", path = "./out" }, { access = "read", path = "./calls" }]
EOF

if [ -z "$SELF_TEST" ]; then
  cd "$W"
  forge test
  exit 0
fi

# Each change to the calls, and what the test must then say.
python3 - "$W/calls" >"$OUT/changes" <<'EOF'
import json, sys

calls = sys.argv[1]
good = [json.loads(ln) for ln in open(calls + "/operations.jsonl")]


def first(test):
    return next((s, i) for s in good for i in range(len(s["what"])) if test(s, i))


def change(name, expected, edit):
    lines = json.loads(json.dumps(good))
    edit(lines)
    with open("%s/%s.jsonl" % (calls, name), "w") as f:
        f.writelines(json.dumps(ln) + "\n" for ln in lines)
    print("%s:%s" % (name, expected))


def at(test, edit):
    s, i = first(test)
    return lambda lines: edit(lines[good.index(s)], i)


def flip(h):
    return h[:-1] + ("0" if h[-1] != "0" else "1")


accepted, refused = (lambda s, i: not s["why"][i]), (lambda s, i: s["why"][i])
change("same", "", lambda ls: None)
change("no-calls", "only 0 sequences", lambda ls: ls.clear())
change("one-missing", "only %d sequences" % (len(good) - 1), lambda ls: ls.pop())
change("accepted", "the contract accepts what the program refuses", at(accepted, lambda s, i: s["why"].__setitem__(i, "x")))
change("refused", "the contract refuses what the program accepts", at(refused, lambda s, i: s["why"].__setitem__(i, "")))
change("answer", "another answer", at(accepted, lambda s, i: s["answer"].__setitem__(i, flip(s["answer"][i]))))
change("paid", "an account is paid another amount", at(accepted, lambda s, i: s["paid"].__setitem__(5 * i, "123")))
change("held", "the contract holds another amount", at(accepted, lambda s, i: s["held"].__setitem__(i, "1")))
change("state", "another state", at(accepted, lambda s, i: s["seen"].__setitem__(-1, flip(s["seen"][-1]))))
change("deployed", "the deployment is accepted", at(accepted, lambda s, i: s.__setitem__("deployed", False)))
EOF
bad=0
while IFS=: read -r name _; do
  i=$((i + 1))
  replay "$i" operations "$name"
done <"$OUT/changes"
(cd "$W" && forge test >"$OUT/logs/self-test" 2>&1) || true
i=1
while IFS=: read -r name expected; do
  i=$((i + 1))
  got=$(grep -A1 "^Ran 1 test for test/Program$i.t.sol" "$OUT/logs/self-test" | tail -1)
  as_expected=""
  case "$got" in
    "[PASS]"*) [ -n "$expected" ] || as_expected=1 ;;
    "[FAIL: "*"$expected"*) [ -z "$expected" ] || as_expected=1 ;;
  esac
  if [ -n "$as_expected" ]; then
    echo "ok   $name: ${expected:-agrees}"
  else
    echo "FAIL $name: expected '$expected', got '$got'"
    bad=1
  fi
done <"$OUT/changes"

# refuses WHAT EXPECTED COMMAND...: it must fail, say so, and write nothing.
refuses() {
  what="$1" expected="$2"
  shift 2
  if "$@" >"$OUT/logs/refused" 2>"$OUT/logs/refused.err"; then
    echo "FAIL $what: not refused"
    bad=1
  elif [ -s "$OUT/logs/refused" ] || ! grep -q "$expected" "$OUT/logs/refused.err"; then
    echo "FAIL $what: expected '$expected'"
    cat "$OUT/logs/refused.err"
    bad=1
  else
    echo "ok   $what: $expected"
  fi
}
refuses "a program with a token" "line 10: .Token" "$INTERP" 1 1 1 13-token-vault/index.verum
cat >"$OUT/never.verum" <<'EOF'
verum 0.1
protocol main {
  setOptions({ connectors: [ETH] })
  participant Host { }
  api A by anyone { f: () -> () }
  Host publishes () {
    reduce ()
      invariant balance() == 0
      while true {
        on api A.f() checking { check(false, "closed") } as k { k(()); next () }
      }
  }
}
EOF
refuses "a function that is never accepted" "never accepted: A_f" sh -c '"$INTERP" 1 5 5 "$OUT/never.verum" >/dev/null'
# A program that does not verify: this script itself, on a compiler that
# refuses everything.
mkdir -p "$OUT/no"
printf '#!/bin/sh\nexit 1\n' >"$OUT/no/reachc"
chmod +x "$OUT/no/reachc"
refuses "a program that does not verify" "exit" sh -c '
  PATH="$OUT/no:$PATH" PROGRAMS=02-calculator "$0" "$OUT/none" >"$OUT/logs/no" 2>&1 && exit 0
  grep -q "the compiler refuses it" "$OUT/logs/no" && ! grep -q "^Ran" "$OUT/logs/no" && echo exit >&2
  exit 1
' "$ROOT/scripts/check-verum-interpreter.sh"
exit $bad
