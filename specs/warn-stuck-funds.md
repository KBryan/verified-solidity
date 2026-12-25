# Feature: warn when money can get stuck

Status on 2026-12-25: **implemented**, with the recommendations under [Decisions](#decisions-needed), which were approved.
This is item 5 of the plan to close the gaps in Verum. It applies to `.rsh` and `.verum` programs alike.

## Feature Description

The compiler warns when a program can hold money and has no way to pay it out, or needs one particular account to act before it can.
It is a warning, **never a proof that money can leave**. The program still compiles, and what is proved and emitted does not change.

## User Story

As the author of a contract that holds money
I want to be told when it depends on one account, or on nobody at all
So that I add a timeout before I deploy it, and not after someone disappears

## Problem Statement

The verifier proves that each step is safe if it happens, not that one can happen.
Reproduced on `main`:

- `research/verum/evidence/limits/never-pays-out.verum` verifies. Its only transfer follows `check(false)`.
- `examples/verum/09-auction` verifies. Only the seller can close it, so an absent seller locks the highest bid. `test_known_limit_an_absent_seller_locks_the_highest_bid` shows this on the EVM.

Nothing in the output mentions either.

## Solution Statement

### The rule

After a program is verified, look at each point where it waits for a transaction, for each currency: the network token, and each token.

1. **Can it hold money here?** Yes, if some way of getting here takes in more than it pays out.
2. **Is there a way out?** Follow the steps that can come next. A way out is a step that ends the program, or one that pays some of that currency and takes in none.
3. If there is none, warn that **nobody** can move the money.
4. Otherwise repeat step 2 for each named account, leaving out every step that only that account can take. If no way out is left, warn that the program **needs that account**.

"Needs" covers more than "only one account can move it": if a payout takes both Alice and Bob, each is reported.

### What makes it precise enough

I switched off each point below in the prototype, except the last two, to see what goes wrong without it.

| Detail | Without it |
|---|---|
| A step that also takes in that currency is not a way out | `09-auction` is missed: every bid repays the last one, and brings in more |
| Equal amounts paid in and out cancel, and known numbers are compared | six contracts are wrongly reported, such as the test `verum_api_by` |
| Constants are followed into a loop's condition | `09-auction` is missed: a bid sets `open = true`, but seems able to leave the loop |
| A step after `check(false)` cannot happen | `never-pays-out` is missed |
| A **proved** invariant `balance() == 0` means that nothing is held | the two fee splitters and `sha256-rawcall` are wrongly reported |
| Money that `getUntrackedFunds` finds is not a payment in | `pq-authority-account` is wrongly reported |
| A named account is fixed: set before the loop, not replaced in it | "the highest bidder" would be one account, though anyone can become it |
| Branches are followed separately | an earlier version cancelled a payment in every branch if one paid it out, and took a pot that grows for empty |

"Only that account" is read from the conditions that the contract checks: `sender == A`, with `and`, `or` and `if`.
This covers a participant's later steps, `by Merchant` and `allowing this == a or this == b`.
Any other rule, such as membership of a `Map`, counts as "someone can".

It uses no solver, so it gives the same answer every time and cannot time out.

### Where it runs

A new module, `Reach.StuckFunds`, is a function from the program that the verifier checked to a list of warnings.
It runs only after everything is proved, because it relies on the invariants.
A program that is refused, or compiled without verification, gets no answer.

### What it says

Text, on standard error, with a new code `RW0007`, one warning for each application:

```
warning[RW0007]: Money can get stuck in this program:
 * Waiting at line 14, it needs `Seller` to pay out its network tokens.
This is a warning, not a proof, and a program without it can have the same problem.
```

For `never-pays-out`: `no step pays out its network tokens`. If the named account is also the only one that pays in, the line adds `(nobody else pays in)`.
Messages are cut at 512 characters, so a long list ends with how many more there are. The two JSON documents have them all.

`--diagnostics`: one entry, `severity: "warning"`, `category: "stuck_funds"`, `code: "RW0007"`, and a new field `stuckFunds` with the list below, whose fields are named `currency`, `needs`, `onlyPayer` and `waitsAt` there.
Its `status` is a new value, `possible`: `failed` would claim a counterexample. `outcome` and `verified` do not change.

`verify.json`: a new field `vr_stuckFunds`, a list of:

| Field | Meaning |
|---|---|
| `sf_currency` | `"network"`, or the token's name in the program |
| `sf_needs` | the account's name, or `null` if no step pays out |
| `sf_onlyPayer` | whether that account is the only one that pays in |
| `sf_at` | the lines where the program waits |

It is `[]` if the analysis found nothing, and `null` if it did not run. `vr_verified` does not depend on it.

## Measurements

I wrote the rule as a script outside the repository that reads the compiler's intermediate files, and ran it on the 593 contracts of 660 programs in the repository.

### `examples/verum`

| Program | Holds money | Warning |
|---|---|---|
| 01 to 04 | no | none |
| 05-coin-toss, 06-rock-paper-scissors | yes | none: if either player stops, the other has a timeout |
| 07-merchant-shop | no | none |
| 08-escrow | yes | **needs `Buyer`**, the only payer |
| 09-auction | yes | **needs `Seller`** |
| 10-multisig-treasury | yes | none: any two of three owners |
| 11-village-granary | yes | none |
| 12-agent-coordination | yes | none: see the false negatives |
| merchant-treasury, `index` and `corrected` | yes | **needs `Merchant`** |
| `foundry-test/caller-rules` | yes | **needs `Merchant`** |
| all `rejected-*` | | not verified, so not analysed |

`never-pays-out` and `payment-bound` in `research/verum/evidence/limits` report **nobody**.

### All programs

| | Contracts |
|---|---|
| Compiled | 593 |
| Can hold money | 166 |
| Warn | **76** |
| – nobody can move it | 6 |
| – needs a named account that is the only payer | 27 |
| – needs a named account, and others pay in | 43 |

I read the source of all six "nobody" results, and each is right about at least one currency: `never-pays-out`, `payment-bound`, the `denial_of_service-auction` mistake, and the tests `verum_targets_reduce`, `pr1078` and `gh-1183`.
I read about a dozen of the 70 others and found no wrong one. I have not read the rest.
It also found something new: in `examples/rental`, `fair` has no timeout on the tenant's reveal, so the tenant can lock both deposits.

The script takes 2 seconds for all of them.

These counts are of the applications that the first version of the script read: for a file with several, not all of them.
With all of them, the script and the compiler both find 83 that warn: 6 nobody, 30 only payer, and 47 others.

## Relevant Files

- `hs/src/Reach/Compiler.hs`: run the analysis after `verify` succeeds.
- `hs/src/Reach/Warning.hs`, `hs/src/Reach/Diagnostics.hs`, `hs/src/Reach/VerifyReport.hs`: the three outputs.
- `hs/src/Reach/AST/LL.hs`, `hs/src/Reach/AST/DLBase.hs`: the program it reads. Not changed.
- `hs/test/Reach/Test_VerifyReport.hs`, `hs/test/Reach/Test_Diagnostics.hs`: lock the JSON fields.
- `scripts/check-verum-playground.sh`: check the expected warnings.
- Docs: `rsh/errors` (`RW0007`), `guide/verum-guarantees`, `guide/compiler-diagnostics`, `guide/verified-solidity`, `guide/verified-solidity-programming` (the liveness checklist, and the pattern where each account collects its own money), changelog.
- `research/verum/capability-matrix.md`, `research/verum/evaluation/README.md` (F5).

The grammar, the parsers, the editor support, the verifier and the connectors do not change.

### New Files

- `hs/src/Reach/StuckFunds.hs`
- `hs/t/y/stuck_funds_*`: the programs under [Testing Strategy](#testing-strategy)

## Contract

**Risk**: R2.
It changes no proof and no emitted code. The harm is a false sense of safety when it is silent, or a warning that people learn to ignore. `verify.json` and the diagnostics are public interfaces.

**Invariants**:

1. Theorems, exit status, Solidity, ABI, TEAL and JavaScript are the same as before, for every program.
2. The words "proved", "safe" and "live" are never used for a missing warning, in any output or document.
3. It runs only on a program whose claims were all proved, and never adds a claim or an `assume`.
4. The same program gives the same warnings, in the same order.
5. Existing fields of the two JSON documents keep their names and meanings.

**Refusals**: none. It refuses no program. `outcome` stays `success`.

**Failure behaviour**:

- Whatever it does not understand counts as "someone can move it", so it misses a problem instead of inventing one. The exception is an amount that it cannot compare, which counts as still held.
- It visits each point once for each currency and account. A step with more than 8 different combinations of payments is merged into one. That never happened in the 593 contracts.

**False positives**: it warns, and the money is not stuck.

- **A step that takes in and pays out amounts it cannot compare.** A pool with only `swap(in, out)` reports "nobody", though a swap can take out more than it brings in.
- **Everything was already paid, but no invariant says `balance() == 0` in so many words.** Stating it removes the warning.
- **The money belongs to the account that it names**, as in `08-escrow`. The warning is true, but nobody else loses. `sf_onlyPayer` says so.
- **A named account that cannot disappear**, such as a contract that always answers.

**False negatives**: it says nothing, and money can get stuck.

- **A condition that is never true, but not plainly `false`**: `check(n > 5); check(n < 3)`.
- **A way out for only part of the money**: a step that pays 1 wei once.
- **An account that changes in a loop**: "only the current leader can withdraw".
- **Rules it does not read**, such as membership of a `Map` or a signature, or an account that the step itself looks up, as in `this == owners[0]`. The last was found while testing.
- **More than one absent account.** It leaves out one at a time, and assumes that the others act before their deadlines. In `12-agent-coordination`, once the deadline has passed only the proposer can end the program (F5).
- **A deadline that never comes** (F6).
- **A recipient that refuses payment** (F4).
- **Money that the program does not know of**, such as ether forced in.

I ran a small program for each of the first two false positives and the first three false negatives, and each behaves as stated.

**ETH and ALGO**: both. The analysis reads the program before it is compiled for either.
It does not know Algorand's own causes, such as an account that has not opted in to an asset.

**Simpler alternatives rejected**:

- *Do nothing, and keep the sentence in the guide.* The two programs above still say only "No failures!".
- *Warn if a loop is `while true` and has no transfer.* Catches `never-pays-out`, and misses `09-auction`.
- *Ask Z3 whether each payout can happen.* Would remove the first false positive and the first false negative. It adds queries to the High-risk verifier, takes longer, and its answer can change with the time limit. The rule can be extended this way later.
- *Prove liveness.* Needs assumptions about who acts and when, and a different kind of verifier.
- *Make it an error.* 76 contracts in this repository would stop compiling, many of them correctly designed.
- *A way to silence it in the source.* Needs new syntax. CI can compare `vr_stuckFunds` with what it expects.

## Implementation Plan

### Phase 1: Foundation
Failing tests, and the output of every program saved for comparison.

### Phase 2: Core Implementation
The analysis, then the three outputs.

### Phase 3: Integration
Goldens, playground script, docs.

## Step by Step Tasks

### 1. Write the failing tests
- The programs below, and the expected warnings of the playground in `scripts/check-verum-playground.sh`.

### 2. Write the analysis
- `Reach.StuckFunds`, on the optimised program that `verify` receives.

### 3. Report it
- The warning, the diagnostic and `vr_stuckFunds`.

### 4. Compare with the prototype on every program
- Explain each difference. Check that Solidity, ABI, TEAL, JavaScript and theorem counts are identical.

### 5. Accept and review the goldens
- 76 programs with a warning have a golden text. Only the warning may be added.

### 6. Update the docs, and run the validation commands

## Testing Strategy

### Unit Tests
The JSON fields of `vr_stuckFunds` and `stuckFunds`, including `[]` and `null`.

### Integration Tests
Each program that warns has a partner that differs only in the fix, and does not:

| Warns | Does not |
|---|---|
| no payout | anyone can trigger the payout |
| payout `by M` | the same, `by anyone`, still paid to `M` |
| only the seller can close | anyone can close after the deadline |
| Alice and Bob in turn, no timeouts: names both | the same, with timeouts |
| a token that is never paid out, beside ether that is | both paid out |

### Negative Cases
- A program that fails verification: no warning, and `vr_stuckFunds` is `null`.
- Each detail under [What makes it precise enough](#what-makes-it-precise-enough) is removed in a scratch build, and a test must fail.
- Each false positive and false negative that I ran becomes a golden test whose comment says that it is a known limit.

### Edge Cases
- Payment in the first step, a payout in the last, nested loops, `closeTo`, a `fork` with several functions.
- A token made by the program, burned tokens, a remote call that pays and returns money, `getUntrackedFunds`.
- `new Contract`: each application is reported by itself.
- An account without a name in the source: the warning gives the line that sets it.

## Acceptance Criteria

1. `never-pays-out.verum` reports that nobody can move its money, and `09-auction` that it needs `Seller`.
2. Each program in `examples/verum` gives the result in the table above, and CI checks it.
3. The warning is in the text, the diagnostics and `verify.json`, and the three agree.
4. Every program has the same exit status, theorem counts, Solidity, ABI, TEAL and JavaScript as before.
5. The results for all 660 programs match the prototype, or each difference is explained.
6. Every false positive and false negative above is in the docs.
7. Each negative case is caught.
8. No golden changes except by the added warning.
9. Compiling is not measurably slower.

## Validation Commands

```bash
cd hs && make expand && make hs-build
scripts/check-goldens.py
scripts/check-verum-playground.sh
python3 scripts/check-verum-guards.py
scripts/check-verified-examples.sh
python3 scripts/check-verum-smartbugs.py
cd hs && make hs-format
make sh-lint      # if a script changed
```

## Work Breakdown

**Complexity**: M — 6 steps, one new module and about a dozen test programs, one subsystem plus docs, no migration.
**Recommended tickets**: 1.
The analysis has no use without its output, and the task asks for one pull request for each item.

| # | Title | Type | Scope | Domain | Priority | Depends On | AC |
|---|---|---|---|---|---|---|---|
| 1 | Warn when money can get stuck | feature | Steps 1 to 6 | backend | 2 | — | 1 to 9 |

## Decisions needed

1. **Warn when the named account is the only one that pays in?** This is 27 of the 76, `08-escrow` among them. I recommend yes, and saying so in the warning. You asked for "only one named account can move them", and a lost key still loses the money.
2. **`.rsh` programs too?** I recommend yes. The analysis is the same, and 55 of the 76 are `.rsh`. The cost is that most of the 69 goldens that change belong to them.
3. **Change `09-auction` so that anyone can close it?** I recommend no, not here: you want the warning to fire on it, and it teaches the limit. The guide would show the fixed version.
