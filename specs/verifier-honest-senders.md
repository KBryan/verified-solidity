# Fix: the honest mode assumes what every sender assumes

Status on 2026-12-30: **implemented** on the branch `fix/honest-senders`, and not reviewed by a maintainer yet.
An AI review found two mistakes in the first version, which are corrected here: see [After the review](#after-the-review).

> This describes a gap in released versions. It is to be published with the correction, and not before.

## Problem

The verifier checks a program twice: with all participants honest, and with none.
When all are honest, it reads the `only` blocks before a publication one after the other, and assumes the `assume`s and `check`s of each.
But one participant sends. So it assumes what **every possible sender** requires of itself, all at once.

If two of them conflict, no such situation exists, and everything after them is proved for free in this mode:

```js
B.only(() => { const x = declassify(interact.x); assume(p == 1); });
C.only(() => { assume(p == 2); });
B.publish(x);
require(x < 5, "x is small");      // proved, and false
```

Without the `assume` of `C`, 0.1.19 refuses this program, as it should.

Nothing has to conflict for a wrong proof. This is proved too, though `B` never checks `p`:

```js
C.only(() => { assume(p == 2); });
B.publish();
require(p == 2, "p is 2");         // proved from what C checked
```

An API in a `fork` is a sender for each of its functions. So two functions with opposite conditions are enough, such as `on` with `check(not up)` and `off` with `check(up)`.
`examples/verum/12-agent-coordination` has this: `execute` needs both workers to be ready, and `cancel` needs that they are not.
`examples/api-map`, which does not verify with `--sol`, has 26 failures listed for the honest mode, and 37 when this is corrected.

### What it costs

| Claim | Affected |
|---|---|
| `require`, and a Verum `check` in `checking`, in a consensus step | **yes**: only the honest mode checks it. The compiler can say that an honest participant's call is not refused, when it can be |
| `assert` and arithmetic inside `only` or `at` | **yes**: only the honest mode reads local code. The frontend can fail where it was proved not to |
| `assert`, arithmetic, invariants and balances in a consensus step | no: also proved with nobody honest, where none of this is assumed |
| `unknowable` | no: the solver is not asked |

The contract checks each `require` when it runs, so a wrong proof of one lets nothing through.
What is lost is the promise that honest participants can go on. If a program needs such a call to pay out, its money can wait for a call that is always refused.
I have not found a way to take money through it. I looked at the claims above, and did not search further.

## Cause

`hs/src/Reach/Verify/SMT.hs`:

- `smt_lm` reads a local block in the current context, and `doClaim` asserts its assumptions there for good.
- `smt_s` opens a scope for each sender only later, at `LLS_ToConsensus`.

The dishonest mode does not read local blocks (`shouldSimulate`), so it is not affected.

The optimizer has the same mistake. `hs/src/Reach/Optimize.hs` runs first, and takes what a participant claimed as known from then on (`DLE_Claim`). For an API, somebody else can make the next call. If that caller's code claims the same, the claim is dropped before the verifier sees it: a false `assert` counts as proved, and an `assume` that the caller does make is lost.

## Solution

Assume a block's conditions **only where its participant sends**.

1. For each participant and publication, declare a fresh boolean, its *guard*: "this participant's code since the last publication ran to its end".
2. Read its `only` blocks with the guard as a path constraint. All that it assumes becomes "if the guard, then".
3. In the scope of a sender, assert **that sender's** guards. The others stay open, so nothing follows from them.
4. In the scope of a timeout, assert none.
5. After a publication, a timeout or a consensus step, and in and after a loop, forget the guards of each API. At the same points, the optimizer goes back to what everybody knows for each API (`forgetApiCaller`). It keeps only the new names of the values that the API's local code defined, because later code can refer to a value by its new name only.

Two details matter:

| Detail | Without it |
|---|---|
| A block is read under the guards of the same participant's **earlier** blocks too | `12-agent-coordination` is refused with a false `mul overflow`: the amount is computed in one block, and its bound is in the block before. I made this mistake first |
| For an API, only the blocks **since the last publication, timeout or `commit`** count. For a `Participant` or a class, all earlier ones do | whoever calls a function later need not be who called it before, and would be credited with checks that somebody else made |

A `Participant` is one machine that runs all its blocks, and its frontend stops at an `assume` that is false. So if it sends now, its earlier `assume`s held, even if somebody else sent then.
The same is true of each member of a class: the emitted backend of a class is the same as that of a `Participant`, and only an API's is not (`ep_isApi`). The first version of this change treated a class as an API, and so refused correct programs.

The change is about 75 lines in the verifier, and 60 in the optimizer.
The guards have a counter of their own: the verifier's usual one also numbers the variables of the emitted code. Definitions stay outside the guard, as `pathAddBound` already does for branches; only what is assumed goes behind it.

## After the review

The first version of this change changed only the verifier, and treated a class as an API. That had two consequences:

- Programs that are correct were refused: a class that used its own values after somebody else's step, and a class or an API that checked the same in two of its steps. The optimizer dropped the second check, and the verifier then forgot the first.
- The false `assert` that the optimizer drops was still proved.

A second review, of the correction, found two more ways in which an API's next caller was credited with an earlier caller's claim. Both are older than this change, and both are closed here:

- A claim in a consensus step was not forgotten at its `commit()`.
- The optimizer kept what a claim said about a value that the API's own code had defined, such as its range.

A value that is defined *after* a claim can still be simplified with it. That is right: the value exists only if the claim held.

| With the corrected change | |
|---|---|
| 1368 programs with `--sol`, against the first version | 1359 give the same verdict, theorems and emitted files. 2 are tests of the correction. 7 take more than 60 s with both |
| `check-goldens.py`, with Algorand's `goal` | all pass |
| `check-verum-regressions.py` | 89 passed, 0 failed |
| `check-verum-false-claims.py 9000 160` | 127 false claims, all refused |

An API that makes the same claim in two calls has one more theorem than before, because the claim is no longer dropped. The large `verifier.rsh` was not run again.

## Measurements

These are of the first version. The compiler before and after the change ran each program, on an Apple silicon Mac.

| With `--sol --no-smt-cache`: `hs/t`, `examples/*/index.rsh`, all Verum examples and evidence | 1348 programs |
|---|---|
| Verified before and refused now, or the reverse | **0** |
| Number of theorems | the same for each |
| Emitted files, for the 517 of the first 1338 that have any | identical |
| Refused both ways, with other failures listed | `api-map` |
| Not finished in 240 s, either way | 4: `pow`, `array_groups`, `erc8001-atomic-swap`, `erc1155-companion` |
| Total time of the 1338 that finish in 60 s | 1764 s before, 1758 s after |

| Without `--sol`: `hs/t`, `examples` | 1286 programs |
|---|---|
| Text of the compiler, up to where it needs `goal` | the same, but for 6 programs that are refused both ways: Z3 finds other values for the counterexample |

Those six goldens were accepted, and only values changed in them.

The slowest programs are the generated ones with hundreds of functions: `random-called` takes 101 s before and 138 s after, `random-guarded` 41 s and 54 s. With a guard for each block, they took about twice as long.

Each of these mistakes, made on purpose, fails a test:

| Mistake | Caught by |
|---|---|
| assert the guards of every sender | `honest_conflict`, `honest_other`, `honest_timeout`, `honest_possible` |
| treat an API as a `Participant` | `honest_api` |
| let the optimizer keep what an API claimed | `honest_same`, `honest_callers` |
| treat a class as an API | `honest_callers` |
| do not forget an API's claims at `commit()` | `honest_api_commit` |
| let the optimizer keep what was claimed about an API's own values | `honest_api_value` |
| leave out the earlier guards inside a block | `honest_senders` |
| assert the guards after a timeout | `honest_timeout` |

`check-verum-regressions.py` passes, and `check-verum-false-claims.py 9000 160` finds 127 false claims, all refused.

The small programs that show the rule:

| Program | Before | After |
|---|---|---|
| `B` and `C` conflict, `require(x < 5)` | verifies | refused, "x is small" |
| `B` relies on what `C` checked | verifies | refused, "p is 2" |
| a false `assert` in `C`'s local block, after `A` and `B` conflict | verifies | refused, "local" |
| `B` relies on its own `assume` from before `A` sent | verifies | verifies |
| an API relies on what an earlier caller checked | verifies | refused |
| the same, where both claims are the same | verifies | refused |
| a `Participant` or a class relies on its own `assume` from before somebody else sent | verifies | verifies |
| an API with `on` and `off` | verifies, partly for free | verifies |

Asking Z3 whether the assumptions on each path can hold together, the last program and `12-agent-coordination` each have one contradiction between assumptions before the change, and none after it.

**Not run then**: what comes after verification for Algorand, because Docker could not start `goal`: most goldens of `hs/t/y` and the examples, and 12 of the 222 other tests. The large `verifier.rsh`, which takes 16 minutes, was not run either.

## Relevant Files

- `hs/src/Reach/Optimize.hs`: `forgetApiCaller`. It runs on every program, for every connector.
- `hs/src/Reach/Verify/SMT.hs` (**High risk**): `SMTCtxt`, `ctxtNewScope`, `smt_lm`, and `go` in `smt_s`. Also the comment on `SharedChecks`, whose argument still holds: the honest context is still the dishonest one with more assumptions.
- `research/verum/assurance/regressions.json`, and the table that `check-verum-regressions.py --write` makes from it.
- `docs/src/rsh/errors/index.md`: the explanation of the honest mode. `docs/src/rsh/local/index.md`: what `assume` promises, and to whom.
- `docs/src/changelog/index.md`.

`hs/src/Reach/Verify/Knowledge.hs` and the generators do not change.

### New Files

`hs/t/n/honest_*` and `hs/t/y/honest_*`: the programs in the table above.

## Contract

**Risk**: R3. It changes what the verifier assumes. A maintainer must review it.

**Invariants**:

1. What a participant assumes is used only for claims in its own local code, and after a publication that it sent.
2. The dishonest mode asks the solver the same questions, in the same order, as before.
3. No claim is removed or skipped. The number of theorems of each program is the same, but for claims that the optimizer dropped because an earlier caller of an API had made them.
4. The change only **removes** assumptions from the honest mode. So a program that it newly accepts would be a mistake in it, except through `possible`, which a contradiction makes fail.
5. The emitted code of a program that verifies is the same.

**Refusals**: a program whose `require` rests on what another participant checked is now refused, with the usual message and counterexample. The correction in the program is for the sender to check it too.

**Failure behaviour**: more queries can end as `unknown`, which is reported as undecided and is not a proof, as before.

**Compatibility**: programs can stop compiling, though none in this repository does. `vr_queries` changes for programs with local code, so a report from an earlier version does not reproduce with this one. That is already so for any other compiler version.

**Alternatives rejected**:

- *Read each sender's blocks inside its own scope.* The clearest reading, and it needs no guard. But a block defines values that later steps use, whoever sends, so all blocks would have to be read again for each sender: n times the work for n functions.
- *Rename and drop the assumptions of the others.* The same rule with a pass over the program. More code, and it has to know which assumption came from where, which the guard says by itself.
- *Refuse programs whose senders conflict.* `on` and `off` is an ordinary, correct API.
- *Only warn about assumptions that conflict.* It misses the second program above, in which nothing conflicts.

## Step by Step Tasks

### 1. Write the failing tests
The seven programs above, in `hs/t/n` and `hs/t/y`. Those that must be refused verify today.

### 2. Make the change
As under [Solution](#solution). Which participants are APIs is in the program (`sps_apis`).

### 3. Compare every program
The table above, again, with the final code. Then the same without `--sol`, for the Algorand and generic connectors, and `verifier.rsh`.

### 4. Look at the time
Done: one guard for each participant and publication, not for each block.

### 5. Record it
The regression entry, the docs and the changelog.

## Testing Strategy

Besides the seven programs:

- **Mutations of the change**, each in a scratch build, and each must fail a named test: assert all guards for every sender; treat an API as a `Participant`; treat a class as an API; let the optimizer keep what an API claimed, or what it claimed about its own values; do not forget at `commit()`; leave out the earlier guards inside a block; assert a guard in a timeout.
- **Edge cases**: `race`, `each`, `fork` inside a loop, an `only` in a consensus step, `when` that depends on a block, a timeout followed by a publication of the same participant.
- **`possible`**: one that failed only because two senders conflict now passes.
- **The dishonest mode**: its part of the solver transcript is byte for byte the same, for ten programs.

## Acceptance Criteria

1. The seven programs give the results in the table.
2. No program in the repository that verified is refused, with or without `--sol`, or each is explained and corrected.
3. No program that was refused is accepted, except through `possible`.
4. Every program has the same number of theorems, and those that verify have the same emitted code.
5. Each mutation is caught.
6. `scripts/check-verum-regressions.py` has an entry `honest-senders`, and passes.
7. The time of the slowest programs is recorded in the pull request.

## Validation Commands

```bash
cd hs && make expand && make hs-build
scripts/check-goldens.py
python3 scripts/check-verum-regressions.py
python3 scripts/check-verum-false-claims.py
scripts/check-verum-playground.sh
cd hs && make hs-format
```

## Not covered

- Two `Participant`s whose earlier blocks conflict, when both have sent since. Then both frontends really had to pass, so the step cannot happen, and what follows is still proved for free.
- `assume`s that are false for a reason of their own. An honest frontend is taken to meet them, by definition.
- Older versions. The code is probably from the original Reach; I tested 0.1.19 and the current source.

## Work Breakdown

**Complexity**: S for the change, M with the comparison. **Recommended tickets**: 1.

## Decisions needed

1. **Publish now, or with the fix?** The fix is small and already tried, so I recommend publishing both together, as for `verifier-block-time.md`.
2. **An advisory?** I recommend a changelog entry and no advisory: contracts still check each `require`, and none has to be replaced. Reconsider if the review finds a way to lose money.
3. **Accept slower verification for programs with hundreds of functions?** I recommend yes, it is up to 1.4 times now.
