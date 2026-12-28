# Proposals

Nothing on this page is supported syntax or behaviour, except proposal 2, which is done.
Proposals 1 to 4 come from friction met while writing the playground or in the recorded agent runs.
No other proposal has been prototyped, so the complexity estimates are judgements.

They start from the escrow, which works today as [level 08](../../../examples/verum/08-escrow/index.verum):

```verum
at Buyer { let (seller, amount, deadline) = reveal((interact.seller, interact.amount, interact.deadline)) }
Buyer publishes (seller, amount, deadline)
  checking { check(deadline <= UInt.max, "the deadline is a block number") }
  paying amount
```

Two things here are not part of the requirement: every name is written three times, and the `check` is always true.

| | Safer? | Simpler? | More expressive? | Recommendation |
|---|---|---|---|---|
| 1. Bound published numbers | no | yes | no | do first |
| 2. Say who may call an `api` | yes | yes | no | done |
| 3. Publish from the interface | no | yes | no | measure with agents first |
| 4. Exact columns | no | yes, for tools | no | do when lowering changes |
| 5. Protocols from the core | evidence only | no | no | after a validator for the lowering |

## 1. Bound published numbers

- **Existing:** `within absoluteTime(deadline)` fails with `sub wraparound` unless the program has `check(deadline <= UInt.max)`.
- **Proposed:** no new syntax.
  The verifier would know that every `UInt` is at most `UInt.max`.
- **Motivation:** the `check` can never fail, so it teaches the wrong lesson.
  Levels 05, 06, 08, 09 and 12 all need it.
- **Formal semantics:** for every value `x` of type `UInt` that is published or read from an interface, `0 <= x <= UInt.max`.
  This is what the type already means on every connector.
- **Lowering:** none.
- **Verification:** adds a fact to the solver, so more programs verify.
  A wrong fact would make proofs unsound, so it needs review, and tests that false claims are still rejected.
  It must not apply to a computed value before that value's own overflow claim is proved.
- **Complexity:** small, in `hs/src/Reach/Verify/SMT.hs`, a high-risk file.
- **Compatibility:** programs that verify still do.
  Golden tests that print counterexamples may change.

## 2. Say who may call an `api`

Done, with two differences: a missing `by` is an error and not a warning, and `by rule` covers a set of accounts or one chosen at run time.
The [spec](../../../specs/verum-api-callers.md) says why.
What follows is the original proposal.

- **Existing:** `api Owner { spend: (UInt) -> UInt }`, with `check(this == Merchant)` in each case.
  Leaving it out verified, until this was [refused](../evidence/limits/anyone-can-withdraw.verum).
- **Proposed:** `api Owner by Merchant { spend: (UInt) -> UInt }`, and `by anyone` for an open one.
  An `api` without `by` would get a warning.
- **Motivation:** the most serious mistake found here that the compiler accepts.
  In the playground, removing the rule from `propose` (level 10), `accept` or `cancel` (level 12) still verifies; with an `assert` as below, each is rejected ([F10](../evaluation/README.md#findings)).
- **Formal semantics:** `api A by P` means that each call to a function of `A` has the precondition `this == P`.
- **Lowering:** add `check(this == P, "only P may call A")` first in every `checking` block for `A`, and `assert(this == P)` at the start of the case.
- **Verification:** two more claims for each case; no new assumptions.
  It covers a single fixed account; a set of owners still needs `check`.
- **Complexity:** medium: the grammar, both parsers, lowering and highlighting.
  `by` becomes a contextual word.
- **Compatibility:** with a warning, none break.
  As an error, every existing `api` would need `by`.
- **Alternative:** only the warning, when a case transfers to `this` or to a participant and nothing constrains `this`.
  It needs no syntax, but it is a heuristic and would miss cases.

## 3. Publish from the interface

- **Existing:** the `at Buyer { ... }` line above, and then `Buyer publishes (seller, amount, deadline)`.
- **Proposed:** `Buyer publishes interact (seller, amount, deadline)`.
- **Motivation:** the names are written three times, and must agree.
- **Formal semantics:** the same as the existing form, for fields that are not functions.
- **Lowering:** to the existing form, on the same line.
- **Verification:** none.
  It does hide `reveal`, which marks where a value stops being private, so `interact` would have to be read as making the values public.
- **Complexity:** small.
- **Compatibility:** none expected; to be checked against the grammar, since `interact` is an ordinary expression elsewhere.
- **Doubt:** it adds a second way to write one thing, against principle 4.
  It should be added only if a benchmark shows that agents or people get the existing form wrong.

## 4. Exact columns

- **Existing:** errors after lowering have a line and no column.
- **Proposed:** no new syntax.
  Lowering would record where each piece of generated text came from.
- **Motivation:** an editor can only underline the whole line, and a line can hold several operations that might fail.
- **Formal semantics:** none.
- **Lowering:** produce a source map with the text, or lower straight into the evaluator, which is already on the roadmap.
- **Verification:** none.
- **Complexity:** medium for a map; large for lowering directly.
- **Compatibility:** the text of errors changes, and so do golden tests.

## 5. Protocols from the core

This is research, and changes neither the language nor the compiler.

- **Existing:** two contracts have a model in Lean, which a person transcribed.
  On [5000 sequences](../evidence/correspondence/README.md) it does what the interpreter and the contract do, state by state, but the theorems are about the transcription.
- **Proposed:** `verum-interp syntax` also writes the handlers of a `reduce`: its state, its `checking`, its `allowing`, its payments and transfers.
  `Import.lean` reads them as a `Contract`, whose bodies are expressions of the core with addresses and transfers.
- **First step:** the merchant treasury, because it needs only one address, two handlers and one transfer.
  It is done when `Treasury.contract` is shown to be the contract that was read, as level 02 is today, and `lifetime_accounting` holds of that.
- **Then:** the coordination example, which needs a phase, a deadline and an end.
  Several steps, `Map`, `parallel` and tokens are a larger piece of work, and should wait until somebody needs them.
- **What it would show:** that the theorems are about the program as the production parser reads it.
- **What it would not show:** anything about the lowering, the verifier, or the emitted contract. Those stay tested.
- **Complexity:** medium, in `hs/app/verum-interp` and in Lean. Nothing in a high-risk file.
- **Rejected:** more models by hand. Each could be transcribed wrongly, and each would have to be kept up to date.

## Not proposed

- **Automatic overflow checks at run time.**
  They would hide the place where a caller can be refused.
- **An `assume` for facts the solver cannot prove.**
  It would replace a failed proof with an unchecked claim.
- **Inferring a deadline.**
  Who is paid when someone is late is a decision, not a default.
