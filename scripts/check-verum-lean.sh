#!/bin/sh
# check-verum-lean: check the formal semantics of Verum, in
# research/verum/formal/lean.
#
# usage: scripts/check-verum-lean.sh [--independent]
#
# It builds the project, with warnings as errors: that checks each proof, runs
# the tests, and audits the axioms. Then Lean's kernel checks the compiled
# proofs again, and compares the principal theorems with Statements.lean, which
# says what each must say. Recorded results of the reference interpreter are
# replayed, on the syntax trees that the parser of the compiler made.
# Last, it tests that these checks find what they are for: an unfinished
# proof, an axiom, a proof by running code, a theorem or a definition that says
# less than it did, and fixtures that are wrong.
#
# --independent also has the proofs checked by nanoda, a checker that shares
# no code with Lean's kernel. It writes a file of 400 MB, and deletes it.
#
# Exit codes: 0, all is well; 1, something is not; 2, wrong usage, or no Lean.
# Needs `lake`, which elan installs (https://github.com/leanprover/elan), and
# python3. No part of the compiler of Verum is used, and none needs this.
# Whether the fixtures are still what the interpreter does is another check:
# scripts/verum-lean-fixtures.py check.

set -eu

ROOT=$(cd "$(dirname "$0")/.." && pwd)
INDEPENDENT=
case "$#:${1-}" in
  0:) ;;
  1:--independent) INDEPENDENT=1 ;;
  *) sed -n '5p' "$0" >&2; exit 2 ;;
esac
command -v lake >/dev/null 2>&1 || { echo "check-verum-lean: no lake; install elan" >&2; exit 2; }

TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
cd "$ROOT/research/verum/formal/lean"

say() { echo "== $*"; }
die() { echo "check-verum-lean: $*" >&2; exit 1; }

say "build: proofs, tests and the audit of axioms"
lake build >"$TMP/build" 2>&1 || { cat "$TMP/build"; die "the build fails"; }
grep -o 'audit: .*' "$TMP/build" || die "the audit did not run"

# A module that nothing imports would be neither built nor audited.
find Verum Tests -name '*.lean' | sort >"$TMP/files"
while read -r f; do
  test -f ".lake/build/lib/lean/${f%.lean}.olean" || die "$f is not built"
done <"$TMP/files"
grep '^Verum/' "$TMP/files" | sed 's/\.lean$//; s|/|.|g' >"$TMP/want"
{ echo 'import Lean'
  echo 'import Verum'
  echo '#eval show Lean.CoreM Unit from do'
  echo '  for m in (← Lean.getEnv).header.moduleNames do IO.println m'; } >"$TMP/Modules.lean"
lake env lean "$TMP/Modules.lean" >"$TMP/modules" || { cat "$TMP/modules"; die "the modules cannot be listed"; }
while read -r m; do
  grep -qxF "$m" "$TMP/modules" || die "Verum.lean does not import $m, so it is not audited"
done <"$TMP/want"

say "kernel: the compiled proofs, again"
lake env leanchecker Verum || die "the kernel refuses a compiled proof"

# There is no sandbox, which would need Linux: it is for judging code that
# somebody else wrote. This is for a change that nobody meant.
statements() { lake comparator --inadvisably-no-sandbox "$@" 2>&1; }

say "statements: the principal theorems say what Statements.lean and StatementsProtocol.lean say"
for config in comparator.json comparator-protocol.json; do
  statements --config "$config" >"$TMP/statements" || { cat "$TMP/statements"; die "a theorem has another statement"; }
  grep -q 'Your solution is okay!' "$TMP/statements" || { cat "$TMP/statements"; die "the comparator says something else"; }
  echo "$(grep -c '"Verum\..*"' "$config") theorems of $config, compared"
done

say "fixtures: recorded results of the reference interpreter"
lake exe verum-fixtures Fixtures/*.jsonl || die "the model and a fixture disagree"
python3 - "$ROOT" <<'PY' || die "a program has changed since its fixture was recorded"
import glob, hashlib, json, sys
bad = 0
for f in sorted(glob.glob("Fixtures/*.jsonl")):
    head = json.loads(open(f).readline())
    if hashlib.sha256(open(sys.argv[1] + "/" + head["program"], "rb").read()).hexdigest() != head["sha256"]:
        print(f, "is about another version of", head["program"])
        bad = 1
sys.exit(bad)
PY

say "self-test: what must be refused is refused"
# refused NAME PATTERN: stdin is a file that Lean must refuse, saying so.
refused() {
  { echo 'import Tests.Audit'; cat; } >"$TMP/$1.lean"
  if lake env lean -DwarningAsError="$3" "$TMP/$1.lean" >"$TMP/$1.out" 2>&1; then
    die "self-test: $1 was accepted"
  fi
  grep -q "$2" "$TMP/$1.out" || { cat "$TMP/$1.out"; die "self-test: $1 was refused for another reason"; }
}
refused unfinished 'sorry' true <<'LEAN'
theorem t : 1 = 2 := sorry
LEAN
refused hidden-unfinished 'uses sorryAx' false <<'LEAN'
theorem t : 1 = 2 := sorry
theorem u : 1 = 2 := t
#audit Verum
LEAN
refused axiom 't is an axiom' true <<'LEAN'
axiom t : 1 = 2
#audit Verum
LEAN
refused by-running 'native' true <<'LEAN'
theorem t : 2 ^ 10 = 1024 := by native_decide
#audit Verum
LEAN
refused partial 'opaque' true <<'LEAN'
partial def f (n : Nat) : Nat := f (n + 1)
#audit Verum
LEAN
# weakened NAME CONFIG MODULE OLD NEW...: a copy of the project, with each OLD
# replaced in the module.
# It must still be proved, and the comparator must refuse it.
mkdir "$TMP/copy"
cp -R Statements.lean StatementsProtocol.lean Verum.lean Verum lakefile.lean lake-manifest.json lean-toolchain .lake "$TMP/copy/"
cat >"$TMP/one.json" <<'JSON'
{"challenge_module": "Statements", "solution_module": "Verum.Compiler.Correctness",
 "theorem_names": ["Verum.verified_erasure"],
 "permitted_axioms": ["propext", "Classical.choice", "Quot.sound"]}
JSON
cat >"$TMP/history.json" <<'JSON'
{"challenge_module": "StatementsProtocol", "solution_module": "Verum.Examples.Lifetime",
 "theorem_names": ["Verum.Coordination.reward_paid_once"],
 "permitted_axioms": ["propext", "Classical.choice", "Quot.sound"]}
JSON
weakened() {
  name=$1 config=$2 module=$3
  file=$(echo "$module" | tr . /).lean
  shift 3
  python3 - "$file" "$TMP/copy/$file" "$@" <<'PY'
import sys
text, pairs = open(sys.argv[1]).read(), sys.argv[3:]
for old, new in zip(pairs[::2], pairs[1::2]):
    assert old in text, old
    text = text.replace(old, new)
open(sys.argv[2], "w").write(text)
PY
  (cd "$TMP/copy" && lake build "$module") >"$TMP/$name" 2>&1 ||
    { cat "$TMP/$name"; die "self-test: $name is not proved, so it tests nothing"; }
  if (cd "$TMP/copy" && statements --config "$TMP/$config") >"$TMP/$name" 2>&1; then
    die "self-test: $name was accepted"
  fi
  grep -qE 'do(es)? not match' "$TMP/$name" || { cat "$TMP/$name"; die "self-test: $name was refused for another reason"; }
}
weakened theorem-with-an-assumption one.json Verum.Compiler.Correctness \
  '(hm : Matches Δ ρ s) : run c s = run c'"'"' s' '(hm : Matches Δ ρ s) (_ : Γ = []) : run c s = run c'"'"' s'
weakened definition-that-asks-for-more one.json Verum.Compiler.Correctness \
  'Prop := ∀ ρ, Conforms ρ Γ → Holds ρ e' 'Prop := (∀ ρ, Conforms ρ Γ → Holds ρ e) ∧ Γ = []' \
  '(hv ρ hρ)' '(hv.1 ρ hρ)'
weakened history-of-no-calls history.json Verum.Examples.Lifetime \
  'theorem reward_paid_once {w : World State} (h : Init w) (cs : List (Attempt Action)) :' \
  'theorem reward_paid_once {w : World State} (h : Init w) (cs : List (Attempt Action)) (_ : cs = []) :'
echo "two weaker theorems and a stronger hypothesis, all noticed"

python3 - "$TMP" <<'PY' || die "self-test: a wrong fixture is not noticed"
import json, os, subprocess, sys
def lines(n):
    return [json.loads(x) for x in open("Fixtures/%s.jsonl" % n)]
def step(f, ok):
    """Changes the first step that has what is changed."""
    def change(ls):
        for c in ls[1:]:
            for s in c["steps"][1:]:
                if ok(s):
                    return f(s)
        raise SystemExit("no such step")
    return change
def put(path, v):
    def f(s):
        for k in path[:-1]:
            s = s[k]
        assert s[path[-1]] != v
        s[path[-1]] = v
    return f
accepted = lambda s: s["expect"]["status"] == "accepted"
paid = lambda s: accepted(s) and s["expect"]["transfers"]
refused = lambda s: not accepted(s)
moved = lambda s: s["expect"]["balanceChanges"]
def bump(s):
    b = s["expect"]["balanceChanges"]
    k = next(iter(b))
    b[k] = str(int(b[k]) + 1)
def expect(wanted, new):
    def f(ls):
        next(c for c in ls[1:] if wanted in c["expect"])["expect"] = new
    return f
def head(k, v):
    return lambda ls: ls[0].__setitem__(k, v)
def syntax(name, change):
    """Changes the syntax tree of a function, as a parser that errs would."""
    def f(ls):
        old = next(x for x in ls[0]["syntax"] if x["name"] == name)
        new = json.loads(change(json.dumps(old)))
        assert new != old
        ls[0]["syntax"][ls[0]["syntax"].index(old)] = new
    return f
def swap(old, new):
    return lambda t: t.replace(old, new, 1)
def other_branch(t):
    x = json.loads(t)
    x["body"]["expr"]["if"][1:] = reversed(x["body"]["expr"]["if"][1:])
    return json.dumps(x)
def unguarded(t):
    return json.dumps(dict(json.loads(t), checking=None))
cases = [
    (1, "expressions", syntax("Ops_add", swap('"+"', '"-"'))),
    (1, "expressions", syntax("Ops_less", swap('"<"', '"<="'))),
    (1, "expressions", syntax("Ops_both", swap('"&&"', '"||"'))),
    (1, "expressions", syntax("Ops_claimed", swap('"assert"', '"check"'))),
    (1, "expressions", syntax("Ops_checked", unguarded)),
    (1, "random-guarded", syntax("Ops_g0", unguarded)),
    (1, "calculator-theorems", syntax("min", other_branch)),
    (1, "calculator-theorems", syntax("average", swap('"2"', '"3"'))),
    (1, "rejected-average-theorems", syntax("average", swap('"+"', '"-"'))),
    (2, "calculator-theorems", lambda ls: ls[0]["functions"].pop()),
    (2, "expressions", syntax("Ops_add", swap('"+"', '"^"'))),
    (2, "expressions", syntax("Ops_add", swap('{"name": "a"}', '{"unsupported": {"line": 1, "what": "it"}}'))),
    (2, "expressions", syntax("Ops_less", swap('{"name": "Bool"}', '{"name": "UInt"}'))),
    (2, "expressions", head("syntax", [])),
    (1, "treasury", step(put(["expect", "returns"], {"UInt": "123456"}), accepted)),
    (1, "treasury", step(put(["expect", "state", "treasury"], {"UInt": "123456"}), accepted)),
    (1, "treasury", step(put(["expect", "terminated"], True), accepted)),
    (1, "treasury", step(put(["expect", "transfers"], []), paid)),
    (1, "treasury", step(put(["expect", "category"], "time"), refused)),
    (1, "treasury", step(bump, moved)),
    (1, "treasury", step(put(["expect", "balanceChanges"], {}), moved)),
    (1, "coordination", step(put(["expect", "transfers", 0, "amount"], "123456"), paid)),
    (1, "inventory", step(put(["expect", "state"], {}), accepted)),
    (1, "calculator", step(put(["expect", "status"], "rejected"), accepted)),
    (1, "coordination-refusals", step(lambda s: s.pop("refuses"), lambda s: "refuses" in s)),
    (1, "treasury-refusals", step(put(["expect", "category"], "check"), lambda s: "refuses" in s)),
    (1, "random-called", syntax("h1", swap('"b"', '"a"'))),
    (1, "expressions", expect("value", {"value": {"UInt": "123456"}})),
    (1, "expressions", expect("failure", {"failure": "check"})),
    (2, "expressions", lambda ls: ls[1].__setitem__("function", "power")),
    (2, "treasury", step(put(["action"], "Owner_steal"), accepted)),
    (2, "treasury", head("format", "verum-conformance/2")),
    (2, "treasury", head("semantics", "verum-core/2")),
    (2, "treasury", head("kind", "poem")),
    (2, "treasury", head("program", "examples/verum/01-hello/index.verum")),
    (2, "treasury", lambda ls: ls.__delitem__(slice(1, None))),
    (2, "treasury", lambda ls: ls.clear()),
]
exe, out, bad = ".lake/build/bin/verum-fixtures", os.path.join(sys.argv[1], "wrong.jsonl"), 0
for n, (want, name, change) in enumerate(cases):
    ls = lines(name)
    change(ls)
    with open(out, "w") as f:
        f.writelines(json.dumps(x) + "\n" for x in ls)
    got = subprocess.run([exe, out], capture_output=True, text=True).returncode
    if got != want:
        print("wrong fixture %d (%s): exit %d, not %d" % (n, name, got, want))
        bad = 1
print("%d wrong fixtures, %s" % (len(cases), "not all noticed" if bad else "all noticed"))
sys.exit(bad)
PY

if [ -n "$INDEPENDENT" ]; then
  say "nanoda: another checker"
  BIN=$(lake env printenv LEAN_SYSROOT)/bin
  test -x "$BIN/nanoda_bin" || die "this Lean has no nanoda_bin"
  lake env "$BIN/leanexport" Verum >"$TMP/export"
  cat >"$TMP/nanoda.json" <<JSON
{"export_file_path": "$TMP/export", "num_threads": 4,
 "permitted_axioms": ["propext", "Classical.choice", "Quot.sound"],
 "unpermitted_axiom_hard_error": false, "nat_extension": true, "string_extension": true,
 "print_success_message": true}
JSON
  "$BIN/nanoda_bin" "$TMP/nanoda.json" >"$TMP/nanoda" 2>&1 || { cat "$TMP/nanoda"; die "nanoda refuses"; }
  grep -o 'Checked [0-9]* declarations with no typechecker errors' "$TMP/nanoda" || { cat "$TMP/nanoda"; die "nanoda says something else"; }
fi

say "all is well"
