# Fix: refuse an `allowing` rule that lets every account call

Status on 2027-01-02: **implemented** on the branch `fix/verum-open-allowing-rules`, and not reviewed yet.

## Problem

An `api` declared `by rule` gives each function `allowing <condition on this>`.
The compiler asked only that the condition mention `this` (`callerRule` in `hs/src/Reach/Verum/Lower.hs`).
It then enforced the rule and proved the `assert` after it, so the guarantees table said "Nobody else can call it: proved".

Two rules that every account passes verify with 0.1.24, with no warning, and a stranger drained a vault with each in Foundry:

```verum
call Vault.withdraw(who, amount) allowing this == Owner or this == who ...   // the caller passes its own address
fn anybody(a: Address) -> Bool = true
call Vault.withdraw() allowing anybody(this) ...
```

Both print `Checked 11 theorems; No failures!`.
The docs tell reviewers to look for `by anyone` and `allowing true`; these rules look like neither.

## Solution

A rule refuses some account, or the program is refused.
Two checks, one in the lowering and one in the verifier.

### 1. The caller chooses the arguments (lowering, `RP0014`)

The rule is split at `and`, `or` and `not`, as the check of open functions already splits a condition (`decidesCaller`).
A part that decides on the caller (it mentions `this`, and is not an ordering `<`, `<=`, `>`, `>=`) must not read an argument of the call.

| Rule | |
|---|---|
| `this == Owner or this == who` | refused: `this == who` reads `who` |
| `match z { 0 => true, _ => this == M }` | refused: the `match` reads `z` |
| `isOwner(this) and amount <= 10` | allowed: `amount <= 10` does not decide on the caller |
| `amount <= balanceOf(this)` | allowed: a limit on an amount (`13-token-vault`) |

The message names the argument, explains `this == who`, and says to move conditions on arguments to `checking`, or to write `allowing true`.

### 2. Some account is refused (verifier)

At the start of the call's consensus block, just before the rule's `assert`, the lowering adds

```js
forall(Address, (who$) => possible((!R'), "the `allowing` rule of A.f lets every account call: write `allowing true` if anyone may call it"));
```

where `R'` is the rule with:

- `this` printed as `who$`, a fresh address;
- each part that reads an argument replaced by `true`, or by `false` under an odd number of `not`s.

The claim comes before the `assert`: if the `assert` failed, as it does for a rule about `balance()` that the payment makes false (`hs/t/n/verum_api_rule_balance.verum`), no state would be left after it, and the claim would fail too.

So `R'` holds for an account whenever the rule holds for it with some arguments, and `possible(!R')` asks for an account that the rule refuses whatever the arguments are.
The quantifiers alternate (is there an account such that, for all arguments, the rule is false?), and replacing the parts that read arguments removes the inner one.
That is sound, not complete: it can only make a rule look more open than it is.

`possible` is an existing Reach claim: the verifier must find the condition satisfiable on the path, when nobody is honest and when everybody is (but see part 3).
It is erased before the connectors, so the contract does not change.

If no `this` is left in `R'`, every mention of `this` is in a limit on an argument, as in `amount <= balanceOf(this)`, and nothing is added.
Such a rule lets every account call with a small enough amount (here 0), and is accepted as a limit.

| Rule | `R'` | |
|---|---|---|
| `anybody(this)` | `anybody(who$)` | refused: always true |
| `this == this` | `who$ == who$` | refused |
| `this == Owner or amount <= 10` | `who$ == Owner or true` | refused: anyone may take 10 |
| `isOwner(this) or who == Owner` | `isOwner(who$) or true` | refused: anyone may pass `Owner` |
| `this == buyer` | `who$ == buyer` | verifies |
| `isOwner(this)`, over a `Map` or an array | `isOwner(who$)` | verifies |
| `this == first or this == second` | the same with `who$` | verifies |
| `isOwner(this) and amount <= 10` | `isOwner(who$) and true` | verifies |
| `amount <= balanceOf(this)` | `true`, no `who$` | nothing added |

### 3. `possible` on a path that honest participants cannot take (verifier)

Reach checks a `possible` claim on *every* path that reaches it.
In the honest mode, each sender has a scope of its own, and a `fork` tests the message again after lowering, so there are paths of one sender into the case of another.
They exist only in the encoding, and no claim is possible on them.
So with two cases in a `reduce`, a `possible` in either case failed, even `possible(n == 1)` with no conditions at all (checked with 0.1.24), and so did any `possible` after a `fork` with two senders.

With the claim at the start of a case, every `reduce` with two `allowing` cases was refused.
Moving it does not help: `.define` is copied into the loop's tail, which is dead after `while true`, and code after a `fork` with two senders has the same paths.

So `verify1` (`hs/src/Reach/Verify/SMT.hs`): in the honest mode, when a `possible` claim is not satisfiable, it asks whether the path itself is, and does not count the claim as failed if the path cannot be taken.
The mode with nobody honest still checks every `possible` claim on each of its paths, where a path that cannot be taken is dead code.

What this gives up: a `possible` after contradictory `assume`s of honest participants is no longer refused by the honest mode.
The dishonest mode does not read local code, so nothing refuses it now; the vacuity warning (`RW0010`) names the `assume`.
No program in `hs/t` or `examples` has such a `possible`: there are three `possible` claims in all, and their goldens do not change.

## Invariants

1. Every `allowing` rule other than `true` either is refused, or gets the `possible` claim before its `assert`, or is a limit whose every `this` is in a part that reads an argument.
2. `by P`, `by anyone` and `allowing true` lower to exactly what they lowered to before.
3. The `check`, the `assert` and the emitted contract do not change; only claims are added, and no assumption.
4. In `hs/src/Reach/Verify/`, only what the honest mode does with a `possible` claim on a path it cannot take changes. `hs/smt2/` does not change.

## What it still misses

- **State that any account can set.** The claim asks for an account that is refused in *some* state that reaches the call, not in every state.
  `allowing this == leader`, where a function open to all sets `leader = this`, verifies (`hs/t/y/stuck_funds_miss_leader.verum`).
  So does `allowing this == owner or expired`, which lets everyone in once `expired` is true; that may be what the author meant.
  Asking for every state is a quantifier alternation again, and would refuse `isOwner(this)` over a `Map` that the verifier cannot bound.
- **States that cannot happen.** The verifier reasons about a loop's state from its invariant, so the account it finds may be refused only in a state that never occurs.
- **A limit that is always true**, such as `amount <= amount + balanceOf(this)`, since a limit on an argument is not checked.
- **`this` inside a function body.** `this` is replaced only where the rule itself writes it.
  A function defined earlier that reads `this` sees the account of the step where it was defined, not `who$`.
- **The wrong account.** `allowing this == buyer` with the wrong `buyer` still verifies.
  The check shows that the rule refuses someone, not that it refuses the right people.

## What it breaks

- A rule that reads an argument to decide on the caller.
  `hs/t/y/verum_api_rule.verum` had `allowing match z { 0 => true, _ => this == M }`, which lets any account call `pick(0)`; it now matches on the loop's state.
  No example, starter, evidence port or doc program has such a rule.
- A program whose `allowing` function can never be called, even when nobody is honest: `possible` then fails.
- Programs with an `allowing` rule check one more theorem in each mode, so the counts in their goldens change.
  So do the counts quoted in `docs/Learn-Verum.html` and the getting-started guide.
- `scripts/check-verum-guards.py` removes a rule by writing `allowing this == this`, which the verifier now refuses itself.
  The ledger (`examples/verum/foundry-test/guards.json`) now says that the verifier notices the loss of each of the seven rules; before, tests noticed three of them.

## Rejected alternatives

- **Refuse any rule that reads an argument.** Simpler, but refuses `amount <= balanceOf(this)` in `13-token-vault` and `verum-hunt/live-vault`, which a reviewer reads correctly as a limit.
- **Only the lowering check.** A test of the text: it cannot see that `anybody(this)` or `this == this` is always true.
- **Leave the verifier alone, and put the claim where the honest mode has one path.** No such place was found: see part 3.
- **A new kind of claim, checked only with nobody honest.** The honest mode would not see it at all, which is what is wanted, but it needs a new constructor of `ClaimType` in every pass that matches on it, and a new primitive in `.rsh`.
- **Only the solver check, with the arguments quantified.** `exists who. forall args. not R` needs a quantifier in the verifier's encoding of the call, in `hs/src/Reach/Verify/`, and `unknown` answers from the solver would refuse programs at random.
- **The solver check with the call's own arguments.** `possible(!R[this := who$])` with the arguments of the call in scope accepts `this == Owner or this == who`: the solver picks `who` different from `who$`. This is the alternation the finding warns about.
- **Some account refused in every state.** See above: it refuses rules over maps, and needs the alternation again.
- **A warning.** Principle 1 is "proved, checked, or refused". The two forms above emptied a vault.

## Tests

- `hs/t/n/verum_allowing_arg.verum` and `verum_allowing_arg_match.verum`: refused by the lowering.
- `hs/t/n/verum_allowing_open.verum` (three open rules) and `verum_allowing_self.verum` (`this == this`): each refused by its `possible` claim.
- `hs/t/y/verum_allowing_rules.verum`: seven rules that verify, including a `Map`, an array and limits.
- `hs/test/Reach/Test_Verum.hs`: which rules are refused by the lowering, which get the claim, and its text.
- The Verum examples, the playground, the starter and the evidence ports keep their verdicts.
- `hs/t/y/honest_possible.rsh`, `hs/t/n/possible_false.rsh` and `hs/t/n/impossible.rsh` keep their goldens.
