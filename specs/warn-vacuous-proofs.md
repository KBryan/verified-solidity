# Feature: warn when a proof holds only because nothing can happen

Status on 2026-12-30: **implemented** on the branch `feat/vacuity-check`, and not reviewed yet.
The results are under [Measurements](#measurements).
The gap in the honest mode that the prototype found ([below](#the-honest-mode-can-be-vacuous)) was corrected first, in #256.

## Feature Description

After a program is verified, the compiler asks Z3 whether the assumptions along each path can all be true together.
If they cannot, everything after them was proved for free, and the compiler warns and names the assumption that made it so.
It is a warning. What is proved, refused and emitted does not change.

## User Story

As the author or reviewer of a contract
I want to be told when a claim was proved only because its step can never succeed
So that I do not take `No failures!` for evidence about code that was never examined

## Problem Statement

From a contradiction, anything follows.
If a step's `check`s and `enforce`s contradict each other, or contradict something that the verifier assumes, each later claim in that step is proved, whatever it says.
Nothing in the output shows this.

It has happened: until #182 the verifier assumed a block time that contradicted every time lock ([verifier-block-time.md](verifier-block-time.md)), and 0.1.15 accepted `hs/t/n/time_lock.verum`, whose claim is false.

## Solution Statement

### The rule

1. Record the commands that the verifier gives the solver, as it gives them, with a tag on each assumption: its cause, place, label and mode.
2. Only if every claim was proved, replay them in a **separate** solver, without the claims' own queries, and ask at the end of each scope whether its assumptions can hold.
3. If a scope cannot be reached, find the first assumption after which that is so.
4. Warn if the cause is a **claim that is assumed**: `check`, `enforce`, `assume`, `require`, or a loop's invariant. Say nothing if it is the condition of a branch.
5. Report only the outermost such scope, and each place once.
6. What a participant's local code assumes is stated behind a guard, which is asserted where that participant sends (see [verifier-honest-senders.md](verifier-honest-senders.md)). If the guard is where it fails, look again with the guard known from the start, to find the `assume` behind it.

`sat` at the end of a path means that all that came before it on that path can hold too, so one question for each path is enough until one fails.

### What makes it precise enough

Without rule 4 it is useless: 1334 of 11,392 scopes in the corpus cannot be reached, and nearly all are right.

| Cause | Why it is not a mistake | Scopes (outermost) |
|---|---|---|
| a case of a `switch` | a `fork` tests the same value again after lowering | 421 |
| the end of a loop | nothing follows `while true` | 154 |
| the condition of an `if` | a branch that is dead for these values | 2 |
| **an assumed claim** | reported | 10, in 5 programs |

### What it says

```
warning[RW0010]: Some proofs hold only because a step can never succeed:
 * After line 17, "b": the conditions up to there cannot all be true.
What follows was proved about something that cannot happen. The lack of this warning is not a proof that a step can succeed.
```

If it was found only when all participants are honest, the line says so.

- `--diagnostics`: one entry, `severity: "warning"`, `category: "vacuous_proof"`, `status: "possible"`, `code: "RW0010"`, and a new field `vacuous` with the list below. `outcome` and `verified` do not change.
- `verify.json`: a new field `vr_vacuous`, a list of `{at, label, cause, mode}`. It is `[]` if nothing was found, and `null` if the check did not run or did not finish.
- `vr_vacuousUndecided`: how many scopes the solver gave up on.

## The honest mode can be vacuous

This was so up to 0.1.20, and is corrected.

The prototype found this in `examples/verum/12-agent-coordination`. It is not a false alarm.

When all participants are honest, `smt_s` reads the `only` blocks before a publication one after the other, in **one** context.
So the assumptions of every sender hold at once, though only one of them sends.
There, `execute` assumes that the workers are ready and `cancel` that they are not, and everything after that is proved for free in this mode.

Reproduced with 0.1.19:

```js
B.only(() => { const x = declassify(interact.x); assume(p == 1); });
C.only(() => { assume(p == 2); });
B.publish(x);
require(x < 5, "x is small");
```

| Program | Result |
|---|---|
| without the `assume` of `C` | refused, correctly: `require`, "x is small" |
| as above | **verifies**, 6 theorems, no failures |
| as above, with `assert(x < 3)` after it | refused, by the mode in which nobody is honest |

**What it costs.** Two kinds of claim are checked in the honest mode alone: `require`, and everything in local code. So the compiler can wrongly say that an honest participant's call will not be refused.
The contract still checks the `require`, and an `assert`, an invariant or a balance in a consensus step is also proved with nobody honest, where these assumptions are not made.

An API with opposite conditions, such as `on` with `check(not up)` and `off` with `check(up)`, is enough, so it is not rare in principle. Among the contracts examined, only one has it.

**Correcting it is not part of this spec.** [verifier-honest-senders.md](verifier-honest-senders.md) does that.
It came first, in #256, and `12-agent-coordination` does not warn now.

## Measurements

### The implementation

The compiler before and after, one after the other for each program, with `--sol --no-smt-cache`, on an Apple silicon Mac that was also doing other work.
The programs are `hs/t`, `examples` and the Verum examples and evidence.

| | |
|---|---|
| Programs | 1338, with 855 applications, of which 556 verify |
| Other verdict, theorems, `vr_queries`, obligations or emitted files | **0** |
| Verified, but the search did not finish, or gave up on a path | 0 |
| Applications that warn | 4: `stuck_funds_miss_never`, `stuck_funds_nobody`, `never-pays-out` and `fail.rsh`. Each has a condition that is never true |
| Total time | 1407 s before, 1524 s after (8% more) |
| Most time added | 12 s, for `data-digest` (11 s before) |

Ten larger programs, with 240 s for each compile:

| | |
|---|---|
| Verdicts, theorems, `vr_queries` | the same |
| Not finished, before or after | 4: `pow`, `array_groups`, `erc8001-atomic-swap`, `erc1155-companion` |
| **The search did not finish in its 30 s, so `vr_vacuous` is `null`** | 3: `sha256-rawcall` (3072 theorems), `random-called` (6776), `random-guarded` (4131) |

So programs with thousands of theorems wait up to 30 s more, and get no answer. The report says so, and the text does not.

`never_passes_constant` also warns, for `check(3 <= 1)`. It verifies, and then the backend refuses it.

With the fault that #182 corrected put back into this compiler, `time_lock.verum` verifies, and the warning names its `enforce`.
`time_first_step` and `time_loop` verify without a warning, as the prototype said.

### The prototype

The prototype reads the `.smt` files that `reachc --intermediate-files` writes, and applies the rule with Z3 4.12.5. It ran `reachc` 0.1.19 with `--sol --no-smt-cache` on an Apple silicon Mac.

| | |
|---|---|
| Programs: `hs/t/y`, `examples/*/index.rsh`, the Verum examples | 633 |
| Not verified with `--sol`, so not examined | 148 |
| Stopped after 40 s of compiling | 4 |
| Contracts examined | 518 |
| Not finished in 25 s: `data-digest`, `sha256-rawcall` | 2 |
| Answers of `unknown` | 0 |
| Programs that warn | **5** |
| Z3 time added, with a question for every scope | 71 s, beside 785 s of compiling (9%); at most 1.2 s for one contract |

Several programs ran at a time, so the times are only good for comparing with each other.

| Program that warns | Verdict |
|---|---|
| `stuck_funds_miss_never` (`check(n > 5); check(n < 3)`) | right. RW0007 misses this one, which is a known limit of that warning |
| `stuck_funds_nobody` (`check(false)`) | right |
| `fail.rsh` (`fail()`) | right, and intended by the test |
| `12-agent-coordination` | right: the gap above |
| `pr220` (`while (false)`) | **wrong**. The prototype sees only `(assert false)`. With the tag of rule 1 it is the condition of a loop, and is not reported |

### Which past faults it would have found

I ran the 47 refused programs of `regressions.json` with the compilers that had the faults.

| Fault | Accepted by | Found |
|---|---|---|
| `block-time`: `time_lock` | 0.1.14, 0.1.15 | **yes**, at the `enforce` |
| `block-time`: `time_first_step`, `time_loop` | 0.1.14, 0.1.15 | no |
| `block-time`, with `if` in place of `enforce` | 0.1.14, 0.1.15 | no |
| `muldiv-product`, `invariant-claims` | 0.1.14 | no |
| `unknowable` | 0.1.14, 0.1.15 | no: the solver is not asked |

So it finds one kind of fault: an assumption that is false **and** contradicts another.
An assumption that is false and contradicts nothing is invisible to it. [verum-false-claims.md](verum-false-claims.md) is what looks for those.

## Relevant Files

- `hs/src/Reach/Verify/SMT.hs` (High risk). `newSolverSet` sees each command, and is where to record them. `doClaim` and `smt_invblock` know the cause, and set the tag. **No command, order or answer may change.**
- `hs/src/Reach/Verify/Shared.hs`: carries the record.
- `hs/src/Reach/Compiler.hs`: runs the check after `verify` succeeds, next to `stuckFunds`.
- `hs/src/Reach/Warning.hs`, `Diagnostics.hs`, `VerifyReport.hs`: the outputs. `DS_Possible` carried a `[StuckFunds]`, and now has a second form.
- `docs/src/guide/verified-solidity/verify.schema.json`: the new fields, **not** `required`.
- `hs/test/Reach/Test_VerifyReport.hs`, `Test_Diagnostics.hs`: lock the fields.
- Docs: `rsh/errors` (`RW0010`), `guide/compiler-diagnostics`, `guide/verum-guarantees`, `guide/verum-agents`, changelog.

### New Files

- `hs/src/Reach/Verify/Vacuity.hs`: the replay and the rule.
- `hs/test/Reach/Test_Vacuity.hs`: the search on small records, and solvers that fail.
- `hs/t/y/vacuous_*`: the programs under [Testing Strategy](#testing-strategy).

## Contract

**Risk**: R2 for the check, because it reads what the verifier did and cannot change it. It edits a file that is rated High, so a human must review that part.
The harm is a false sense of safety when it is silent.

**Invariants**:

1. For every program, the exit status, the theorems, `vr_queries` and all emitted code are the same as before.
2. It runs only when every claim was proved. It never adds a claim or an assumption to the verifier's solver.
3. `unknown`, a time limit and a crash are never reported as "nothing found": `vr_vacuous` is `null`, or `vr_vacuousUndecided` is above 0.
4. No output or document says that a program without the warning is not vacuous.
5. The same program gives the same warnings in the same order, unless a time limit is reached.

**Refusals**: none.

**Failure behaviour**: each question has 1 second, and the whole check 30 seconds. After that it stops, and `vr_vacuous` is `null`. It has a solver of its own, so if that crashes the verdict stands. The record is dropped after the check, and is not kept with `--stop-after-eval` or `--sim`.

**False positives**: a step that is meant to be impossible, such as `check(false)` or `fail()`. The warning is true, and may be unwelcome.

**False negatives**:

- An assumption that is false but contradicts nothing.
- A contradiction with the condition of an `if` or a `switch`. Rule 4 leaves out all of these on purpose.
- A contradiction with the range of a result, if the program turned off the proofs about arithmetic. Only claims are reported.
- An `enforce` inside a local `if`. The verifier states it as "if this branch, then", so the context as a whole can still hold.
- Anything on which Z3 answers `unknown`.
- Claims that the solver is not asked, such as `unknowable`.

**ETH and ALGO**: both. Each connector is verified by itself, and `UInt.max` differs, so a contradiction can exist for one only. The report has the connector in `mode`.

**Simpler alternatives rejected**:

- *Ask in the verifier's own solver.* Fewer lines, but it changes `vr_queries` and the state that later claims are decided in.
- *Use `possible(...)`.* The author has to write it, and whoever does already suspects the problem. It is also not in Verum.
- *Ask after every assumption.* Finds the same. It costs a question for each assumption where one for each path is enough.
- *Unsat cores.* They would name all the conditions that conflict, which is a better message. `newSolverSet` has them commented out. It can be added later without changing the rule.
- *Make it an error.* A step that never succeeds is sometimes intended, and stopping on it would make this part of the verdict.
- *Report every scope that cannot be reached.* See the table above.

## Step by Step Tasks

### 1. Write the failing tests
The programs below, with the expected warnings.

### 2. Record the commands
With tags, in `newSolverSet`, `doClaim` and `smt_invblock`. Then check invariant 1 on all goldens **before** going on.

### 3. Write `Reach.Verify.Vacuity`, and call it

### 4. Report it
The warning, the diagnostic, `vr_vacuous`, `vr_vacuousUndecided` and the schema.

### 5. Compare with the prototype
On the same 633 programs. Explain each difference; `pr220` must be gone.

### 6. Review the goldens, update the docs, run the validation commands

## Testing Strategy

Each program that warns has a partner that does not:

| Warns | Does not |
|---|---|
| `check(n > 5); check(n < 3)` | `check(n > 5); check(n < 9)` |
| an `enforce` that contradicts the loop's invariant | one that does not |
| one participant whose own `assume`s conflict, reported for the honest mode only | the same, without the conflict |

Also:

- **The fault itself.** In a scratch build, make `PGT` mean `last + 1` again. `time_lock.verum` must verify **and** warn at its `enforce`. This is the test that the feature does what it is for.
- **No warning**: code after `while true`, a `fork` with three functions, `while (false)`.
- **Known limits**: an `enforce` in a local `if`, and the `if` form of the time lock in the scratch build. Each is a test whose comment says so.
- **Failure**: a solver that always answers `unknown`, one that stops half way, and a time limit of 0. `vr_vacuous` is `null` or the count is above 0, and the verdict is unchanged.
- **A refused program**: no warning, and `vr_vacuous` is `null`.

## Acceptance Criteria

1. With the block-time fault put back, `time_lock.verum` warns at its `enforce`.
2. The right results above are reported, and `pr220` is not. `12-agent-coordination` is reported only if the honest mode is not corrected yet.
3. Every golden has the same theorems, `vr_queries` and emitted code as before.
4. The text, the diagnostics and `verify.json` agree.
5. Each failure case above leaves the verdict unchanged, and is visible in the report.
6. Compiling the corpus takes at most 10% longer.
7. The false negatives are in the docs.

## Validation Commands

```bash
cd hs && make expand && make hs-build
scripts/check-goldens.py
python3 scripts/check-verum-regressions.py
scripts/check-verum-playground.sh
cd hs && make hs-format
```

## Work Breakdown

**Complexity**: M

| # | Title | Type | Scope | Priority | Depends On | AC |
|---|---|---|---|---|---|---|
| 1 | Record what the verifier assumes, with its cause | refactor | Step 2 | 2 | — | 3 |
| 2 | Warn about vacuous proofs | feature | Steps 1, 3 to 6 | 2 | 1 | 1, 2, 4 to 7 |

[verifier-honest-senders.md](verifier-honest-senders.md) comes before both.

## Decisions needed

The first two were about the honest-mode gap, and #256 settled them.

1. **On by default?** It is, and there is no option to turn it off. A check that has to be asked for would not have been on when 0.1.15 was released.
