# Feature: say who may call an `api`

Status on 2026-12-24: design 2 is implemented; the owner left the choice of design open ("use the best approach").
The rest of this page is the comparison as it was before that.

## Problem

`Owner` in `api Owner { spend: (UInt) -> UInt }` is only a name.
If the author forgets `check(this == Merchant)`, anyone can empty the treasury, and the program [still verifies](../research/verum/evidence/limits/anyone-can-withdraw.verum).
In the playground, the same holds for `propose` in level 10, and for `accept` and `cancel` in level 12.

## Recommendation

Build the simpler alternative, **one clause and no new declaration syntax**, rather than the three forms.
Both turn a forgotten rule into a rejected program, and both were tried on levels 10 and 12.
The clause does it with one new word instead of four, and with one way to write a rule instead of two.

## Design 1: three forms

```verum
api Owner by Merchant { spend: (UInt) -> UInt }          // one participant
api Customer by anyone { pay: (UInt) -> UInt }           // deliberately open
api Owner by rule { propose: ..., approve: ... }         // each handler states its rule

on api Owner.approve(id, to, value)
  allowing isOwner(this)
  checking { ... }
  as k { ... }
```

- `by P` is the rule `this == P` for every handler of the API.
- `by anyone` adds nothing, and records that the API is open.
- `by rule` requires `allowing e` on every `call` and `on api` of the API. A missing one is an error. `allowing true` marks one open function.
- `allowing` on an API that is not `by rule` is an error.
- An `api` without `by` compiles, with a warning.

`rule` is a placeholder; see [Names](#names).

## Design 2: one clause

```verum
api Owner { propose: ..., approve: ... }                 // unchanged

on api Owner.spend(amount) allowing this == Merchant checking { ... } as k { ... }
on api Owner.approve(id, to, value) allowing isOwner(this) checking { ... } as k { ... }
on api Customer.pay(amount) allowing true checking { ... } paying amount as k { ... }
```

- Every `call` and `on api` may have `allowing e`.
- **All or none, for each protocol.** If one handler has the clause, a handler without it is an error.
- A protocol with an `api` and no `allowing` at all compiles, with one warning for each `api`. This is what keeps existing programs working.

## What both designs share

**Lowering.** The rule `e` becomes, on its own line, `check(e, "...")` ahead of the author's checks, and `assert(e, "...")` as the first item of the consensus block.
The check enforces the rule.
The assert makes the verifier notice if the lowering ever loses the check.
Nothing is assumed that was not checked.

**A rule must be about the caller.** `allowing amount > 0` says nothing about who calls.
So the rule must mention `this`, or be exactly `true`; anything else is an error.
This is a check of the text, and it does not show that the rule is right: `allowing this == this` passes it.

## Levels 10 and 12

| Handler | Design 1 | Design 2 |
|---|---|---|
| 10 `Anyone.deposit` | `api Anyone by anyone` | `allowing true` |
| 10 `Owner.propose`, `Owner.approve` | `api Owner by rule`, `allowing isOwner(this)` twice | `allowing isOwner(this)` twice |
| 12 `Worker.accept` | `api Worker by rule`, `allowing this == first or this == second` | the same clause |
| 12 `Agent.execute` | `api Agent by rule`, `allowing true` | `allowing true` |
| 12 `Agent.cancel` | `allowing this == Proposer` | the same clause |

Neither level can use `by P`: level 10 has a set of owners, and level 12 mixes open and restricted functions in one API.
Conditions that are not about the caller, such as `ready(phase)`, stay in `checking`.

I wrote the lowered form of both levels by hand, in today's Verum:

| Program | Result |
|---|---|
| Level 10 with the rules | verifies, 88 theorems (85 today) |
| Level 12 with the rules | verifies, 101 theorems (95 today) |
| Level 10, `check` removed from `propose` | rejected by the new assert (verifies today) |
| Level 12, `check` removed from `accept`, or from `cancel` | rejected by the new assert (verifies today) |
| Level 11, with the rules `isNone(waiting[this])` and `isWaiting(this)` | verifies; rejected with the second check removed |
| `anyone-can-withdraw`, with `this == Merchant` | verifies; rejected with the check removed |

The two designs lower to the same text, so these results hold for both.
They were compiled for ETH only.

## The six questions

1. **`P` has not published yet.** Reach refuses the comparison in `call`, `reduce` and `fork` alike: `RE0085: Value cannot exist at runtime: <participant: "N">`. This is safe but unclear. The lowering should refuse it first, when no step of `P` comes earlier in the text: "`N` has not published yet, so its address is not known here". Reach still catches the cases that this misses.
2. **`call` without `checking`, or without a block.** Without `checking`, the lowering adds one; it takes the call's parameters, so a rule may use them (tried: verifies). A `call` without a block is already refused, with `RAPI0003`, because it never answers its caller. So the assert always has a block to go in.
3. **Is `anyone` reserved?** Not today: a participant named `anyone` or `rule` compiles. In design 1, `by anyone` would then have two readings, so it must be refused when a participant has that name. Design 2 has no such words.
4. **An API for a set of accounts.** Not `by anyone`. Design 1 uses `by rule`; design 2 needs nothing extra. In both, writing the rules is what silences the warning.
5. **How a warning gets out.** `lowerVerum` returns its warnings beside the text, and `hs/src/Reach/Parser.hs` passes each to `emitWarning` as a new `RW0007`. An existing warning sent through `emitWarning` was seen both on the terminal and in the `--diagnostics` file, with severity `warning`. A program that fails to lower reports only its error.
6. **Goldens.** At most 31 change, with 38 `api` declarations: 24 in `examples`, 5 in `hs/t/y` and 2 in `hs/t/n`. If the examples get rules instead of the warning, their theorem counts change.

## Limits found by experiment

- **A rule is evaluated twice,** before and after the payment. `allowing balance() == 10` with a payment is therefore rejected, although its check passed. That is safe but surprising, so the assert's message must say that the rule has to hold at the start of the block too.
- **A rule with an effect is refused.** Reach does not allow a transfer in a check (`RE0031`).
- **A rule that is wrong still verifies.** Both designs catch a missing rule, not a mistaken one.

## Names

| Word | Design | In use as a name today |
|---|---|---|
| `by` | 1 | yes: a field in level 10, and a value in `verum_reference.verum` |
| `anyone` | 1 | no |
| `rule` | 1 | no |
| `allowing` | both | no |

- `by` has to be contextual: special only between an API's name and its `{`. Level 10 then still compiles, because its `by` is inside a record.
- `allowing` would be a clause keyword like `checking`, which may not be used as a name. That breaks any program outside this repository that has the name.
- Instead of `rule`, `by caller rule` reads better but adds a word. `by each` clashes with the step `each`.

## Comparison

| | Design 1: three forms | Design 2: one clause |
|---|---|---|
| Forgotten rule, API declared with `by` or protocol using `allowing` | error | error |
| Forgotten rule, old program | warning | warning |
| New words | `by`, `anyone`, `rule`, `allowing` | `allowing` |
| Ways to say "only Merchant" | two: `by Merchant`, or `by rule` with `allowing this == Merchant` | one |
| Where a reader finds the rule | in the declaration, or in the handler | always in the handler |
| Repetition | none for a single account | one clause for each function |
| Going from one owner to a set | change the declaration, then add a clause to every handler | edit the clauses |
| Changes to the grammar | declarations, and both kinds of handler | both kinds of handler |

What design 2 gives up: the declaration no longer shows who may call, and an API for one account repeats its rule.
[Principle 4](../research/verum/philosophy.md) asks for one way to write each thing, and principle 7 for a construct to earn its place, which is why I recommend it.
If the rule should be visible in the declaration, choose design 1.

### Also considered

- **Only a warning, when nothing constrains `this`.** No syntax, but it is a heuristic: it would miss cases, and it would fire on every API that is meant to be open.
- **`by P` and `by anyone` alone.** It has no honest answer for levels 10 and 12.

## Contract, for either design

**Risk:** R3. A mistake could let the wrong account withdraw.

- Every rule produces both the check and the assert, or the program is refused.
- A program that uses none of the new syntax emits the same Solidity as before.
- Each construct stays on its source line.
- Nothing is assumed, and `hs/smt2/` does not change.

## Tests, once a design is approved

- `anyone-can-withdraw` with its rule verifies. In Foundry, a stranger's call reverts and the merchant's succeeds.
- The same for `call`, `reduce` and `fork`, each with and without `checking`.
- With the generated check removed from the lowering for the test, the generated assert rejects the program.
- One golden for each new error and for the warning; one with `by` as an ordinary name.
- Emitted Solidity of every existing example, compared before and after.
- All of it for ETH and ALGO.

## To decide

1. Design 1 or design 2? I recommend 2.
2. If design 1, which word replaces `rule`?
3. Should the examples get rules in the same PR? I recommend yes: otherwise each `api` in them warns.
