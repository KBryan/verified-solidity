# Feature: Try to prove random false claims about steps, time, loops, maps and secrets

Status on 2026-12-28: **proposed**. A prototype was run, and its results are below. Nothing here is implemented.

## Feature Description
`scripts/check-verum-false-claims.py` writes small random Verum protocols, finds claims in them that are false, and checks that `reachc` refuses each one.
It tests the verifier in the only way that shows unsoundness: by trying to prove something false.

This exists for pure functions of two numbers ([`verum_functions.py`](../scripts/verum_functions.py)), and it found the fault with constant arithmetic on its first run.
Those programs have no steps, time, changing loop state, maps or secrets.
Five of the 13 corrected faults in [`regressions.json`](../research/verum/assurance/regressions.json) were about exactly these: `block-time`, `invariant-claims`, `reduce-order`, `map-capture` and `unknowable`.

## User Story
As a maintainer responsible for the soundness of the verifier
I want random protocols with claims that are known to be false, on every pull request
So that a verifier that proves one of them is noticed by CI, and not by whoever loses money

## Problem Statement
Most tests expect a proof, and such a test cannot tell a true claim from a false one.
The regression matrix holds the false claims that somebody already thought of.
Outside pure functions, nothing looks for the others.

## Solution Statement
Four kinds of programs, and two judges that share nothing with the verifier.

| Kind | What is random | Who says that a claim is false |
|---|---|---|
| `steps` | two or three steps in a row, each with its block time, waits such as `t1 >= t0 + 10`, and assertions about times and arguments | the reference interpreter |
| `invariants` | a loop whose invariant may contain `enforce` or `assert`, and cases that change its state | the reference interpreter |
| `maps` | a loop with a map, a `Map.reduce` whose function may depend on the order, or on loop variables that change | the reference interpreter |
| `secrets` | values computed from published ones, in `at` and `publishes` blocks, then `unknowable(Bob, Alice(y))` | the way the program was made: `y` is a function of published values, so Bob can compute it |

**The rule for the first three kinds.**
The interpreter runs random calls until a claim is false.
*That claim must be among those that `reachc` refuses.*

It is right for one claim even if others fail too.
On that run every earlier claim, check and invariant held.
So whatever the verifier may assume at that point is true on the run, and a sound verifier cannot prove the claim.
Only the **first** false claim counts: the verifier assumes a claim after checking it, so a later one may be "proved" from an earlier false one.

**Two rules for making programs**, both learned from the prototype:

1. Each claim has a line and a label of its own, so that a refusal can be matched to it.
2. Invariants **hold at the start**. The first prototype drew them freely; most were false at once and were refused for a trivial reason. It did not notice `invariant-claims` in 87 loop programs that had a false claim. When they hold at the start and only a later call breaks them, it does.

### What the prototype found
It ran on 2026-12-28 on an Apple silicon Mac, with the released compilers, and with a scratch build of 0.1.17 in which one correction at a time was switched off.

| Fault | Compiler that has it | Programs with a false claim | Fault noticed | Same programs, 0.1.17 |
|---|---|---|---|---|
| `block-time` | 0.1.14, 0.1.15 | 53 | 19 in each: 13 programs accepted, 6 refused but not for this claim | all 53 refused |
| `invariant-claims` | 0.1.14 | 21 | 10 | all 21 refused |
| `reduce-order` | scratch build | 58 | 5 | all 58 refused |
| `map-capture` | scratch build | 35 | 17 | all 35 refused |
| `unknowable` (part of it: what can be computed) | scratch build | 80 | 46 | see below |

The largest of these runs took 51 seconds, with ten programs at a time.
These are numbers for one generator and a few seeds. They are not a rate at which faults are found.

**With `secrets`, the prototype found a new fault.**
0.1.17 accepted 3 of the 80 programs: a false claim about a value that the program computes twice, if the other copy was published.
[#217](https://github.com/KBryan/verified-solidity/pull/217) corrected it on 2026-12-28, and since then 300 of 300 are refused.

## Relevant Files
- `scripts/verum_functions.py`: the generator for functions. Its rule that a seed gives the same text everywhere (only `random.random()` is used) applies here too. The prototype broke it with `choice` and `randrange`.
- `scripts/verum-correspondence.py`: the pattern for outcomes, findings, seeds, `JOBS` and `--self-test`. `judge` and `verdicts` do the same for functions.
- `scripts/check-verum-regressions.py`: exit codes, and a stand-in `z3`.
- `hs/app/verum-interp/lib/VerumInterp.hs`: `loop` checks invariants. See step 1.
- `hs/test/Reach/Test_VerumInterp.hs`: tests of the interpreter.
- `research/verum/assurance/regressions.json`: where each new finding gets a case.
- `.github/workflows/ci.yml`: job `verum-semantics`.
- `hs/src/Reach/Verify/`, `hs/src/Reach/Optimize.hs`: **read only** here.
- `research/verum/assurance/README.md`, `research/verum/assurance/reference-interpreter.md`, `AGENTS.md`: documentation.

### New Files
- `scripts/verum_protocols.py`: the generator. It says nothing about what a program means, except for `secrets`.
- `scripts/check-verum-false-claims.py`: runs, judges and reports. Has `--self-test`.
- `research/verum/evidence/false-claims/README.md` and `results.json`: the recorded experiment.
- `research/verum/evidence/false-claims/faults/*.patch`: switches off one correction each, for the scratch build.

## Contract
**Risk**: R2 — if the check is green although it tests nothing, or explains a false proof away, an unsound verifier looks tested. It cannot change what `reachc` accepts or emits. The paths it touches are not rated High. A correction of anything it finds is in `Verify/` or `Optimize.hs`, is R3, and needs its own spec and human review.

**Invariants**:
- I1. A program that `reachc` accepts, although the interpreter saw a false claim or `y` is computable, is a `FALSE_PROOF`, and the run fails.
- I2. So is a refused program whose first false claim is not among the refused ones.
- I3. Only the first false claim of a run is used.
- I4. A claim that the solver did not decide counts as not proved. It is reported apart from refusals with a counterexample.
- I5. A program in which no false claim was seen shows nothing. It is counted as `NOTHING_SEEN`, and never as agreement.
- I6. A run fails if a kind has fewer false claims than its minimum, so a generator that has stopped working is noticed.
- I7. The same seed gives the same programs, calls and judgement on every machine, apart from what the solver decides in its time limit.
- I8. Nothing is added to `reachc` for this. A switch that turns off a correction may exist only in a patch that nobody ships.

**Refusals**:
- The interpreter does not support a program, or `reachc` refuses it for another reason than a claim, such as a syntax error: `INVALID_PROGRAM`, and the run fails. The generator must be corrected. The prototype needed this: one run of `secrets` had 80 "refusals", and all were a wrong name for a secret.
- A false claim that cannot be matched to a line: `INFRASTRUCTURE_FAILURE`, never a pass.
- A tool that is missing: exit 3 before anything is run.

**Failure behaviour**: each program has a temporary folder and a time limit of its own. One that stops or runs out of time is an `INFRASTRUCTURE_FAILURE`, and the others go on. Findings already made are kept, and exit 1 wins over exit 3. Each finding is written to `OUTDIR` with its seed, program, calls and the two answers.

**Simpler alternative rejected**:
- *More cases by hand in `regressions.json`.* They hold what somebody thought of. In the prototype, random programs noticed five known faults, and more.
- *More kinds in `verum_functions.py`.* Its programs are lists of independent functions, judged by calling each with fixed arguments. A protocol has state and needs sequences of calls. Sharing the code would complicate both.
- *Comparing with the emitted contract.* That needs a program that verifies, and is about translation. `check-verum-differential.sh` does it.
- *A general library for random programs and for making them smaller.* A seed and a program of about 30 lines can be made smaller by hand.

## Implementation Plan
### Phase 1: Foundation
Correct what the interpreter says about checks in an invariant.

### Phase 2: Core Implementation
Write the generator and the judge. Show that they notice the known faults.

### Phase 3: Integration
Run it in CI, record the experiment, and say what it does not show.

## Step by Step Tasks
IMPORTANT: Execute every step in order, top to bottom.

### 1. Make the interpreter call a failed check in an invariant a false claim
- Today `loop` lets `Refused ByCheck` out of an invariant, so the call counts as refused. But the contract does not have the invariant, and the verifier has to prove the check (`invariant-claims`). On `hs/t/n/verum_invariant_enforce.verum` the interpreter reports 375 refused calls, and should report a false claim.
- Turn it into `FalseClaim`, with the line of the invariant. A check outside an invariant stays a refusal.
- Add a unit test, and `"interpreter": "false-claim"` to that case in `regressions.json`.
- Describe it in `reference-interpreter.md`.

### 2. Write `scripts/verum_protocols.py`
- Four functions, `steps`, `invariants`, `maps` and `secrets`, from a seed to a program. Take choices from `random.random()` only.
- Choose the initial state first, and then an invariant that is true in it.
- Give each claim its own line and label. Put `enforce` in a function that the invariant calls on a line of its own.
- `maps`: reductions that depend on the order (the last entry; a function such as `if a == 0 { b } else { a }`) and some that do not (maximum, minimum, the sum that stops at `UInt.max`); functions and initial values that mention a loop variable; cases that write, delete, or leave the map alone and change the variable.
- `secrets`: a chain of one to four expressions, each over published values and earlier ones: `%`, `/`, `if`, comparisons, `digest`. Any two may be equal, and the claim can be about any of them: that is how #217 was found.
- At most one operation that is hard for the solver, as `hard` decides for functions.

### 3. Write `scripts/check-verum-false-claims.py`
- `usage: check-verum-false-claims.py FIRST COUNT OUTDIR`, or `--self-test`.
- Run the interpreter first: 150 sequences of up to 8 calls. Its exit code 4 is a false claim, 0 and 5 are `NOTHING_SEEN`, 2 and 3 are `INVALID_PROGRAM`. Compile only the programs with a false claim; the others can show nothing. This saves about a third of the work.
- Compile with `--sol --disable-reporting --no-smt-cache --verify-timeout 5000 --diagnostics`.
- Match claims by line and kind. An invariant that calls a function is also matched by the line of the check in the function. An invariant that a call makes false must be refused after a call. A refusal for the order of a map counts only if the map had two entries.
- `reachc` lists a repeated claim once. If the diagnostics have omitted repeats and the claim is not among them, compile again with the other assertions as `enforce` before calling it a `FALSE_PROOF`. Do not take them out: the false proof can rest on what they let the verifier assume.
- Outcomes: `REFUSED`, `UNDECIDED`, `NOTHING_SEEN`, `FALSE_PROOF`, `INVALID_PROGRAM`, `INFRASTRUCTURE_FAILURE`. Exit 0, 1, 2 or 3, as in the other scripts.

### 4. Show that it notices faults
- `--self-test` uses the released compilers. 0.1.15 has `block-time`, and 0.1.14 also has `invariant-claims`. Take them from the release, check their digests, and expect at least one `FALSE_PROOF` of each kind on fixed seeds. Add the digests to `DEPS`:
  - `reachc-0.1.14-linux-x86_64.tar.gz`: `43623c289ccbe66780cf8772ab40e3c8487c70795181d3c8ef0b93028f6c275d`
  - `reachc-0.1.15-linux-x86_64.tar.gz`: `eca42cd0d95b30d97a443eed62a1f3ecd55a6c069b9aeefab9a5c781cef3b487`
- The other three faults were corrected before the first release. Write one patch for each, build in a copy of the repository outside it, and record the result. This is done by hand and not in CI, because it builds the compiler.
- Add the negative cases below, with stand-ins for `reachc` and the interpreter.

### 5. Run it, and record the experiment
- Seeds 1 to 1000 with the compiler of the day, in parts that run at the same time.
- For each `FALSE_PROOF`: do not publish it. Make it small, tell the maintainer, and add it to `regressions.json` with its correction.
- Write the evidence as in `evidence/correspondence`: question, method, versions, results, threats to validity.

### 6. Add it to CI and to the documents
- A step in `verum-semantics`: the self-test, then a fixed range of seeds that is the same for each pull request. On the weekly schedule, use four times as many programs, and the run number times that as the first seed, so that no two runs have the same.
- Do not add a list of known failures: the point is that there are none.
- CI logs are public. When the scheduled run finds something, print the seed and the kind, and not the program.
- `AGENTS.md`: the commands. `assurance/README.md`: what is covered now, and the limits below.

### 7. Validate
- Run every command under Validation Commands. Ask for a review by someone who did not write it, with the rule and the invariants, and ask them to find a case in which the rule is wrong.

## Testing Strategy
### Unit Tests
- Interpreter: a check that fails in an invariant is a false claim. The same check in a case is a refusal.
- Generator: the text for seed 1 of each kind has a recorded digest, and each invariant holds in the initial state.

### Integration Tests
Fixed seeds against 0.1.14, 0.1.15 and the current compiler.

### Negative Cases
| Contract | Try | Must happen |
|---|---|---|
| I1 | A `reachc` that accepts everything | every program with a false claim is a `FALSE_PROOF`, exit 1 |
| I2 | Take the right claim out of the diagnostics of a refused program | `FALSE_PROOF`, exit 1 |
| I3 | A program with two false claims, where only the second is not refused | no finding |
| I4 | A `z3` that always answers `unknown` | all `UNDECIDED`, exit 3 |
| I5 | A program without a false claim | `NOTHING_SEEN`, not compiled |
| I6 | A generator that writes only true claims | exit 3, with the kind named |
| I7 | The same seed twice, with different `JOBS` | the same results |
| Refusal | A program with a syntax error | `INVALID_PROGRAM`, exit 3 |
| Refusal | No interpreter on `PATH` | exit 3, nothing run |
| Failure | A `reachc` that stops for one program | that program not judged, the others are |
| Known faults | 0.1.15 on `steps`, 0.1.14 on `invariants` | at least one `FALSE_PROOF` each |

### Edge Cases
- Two steps in one block, and a deployment at block 0.
- A map that is empty, that has one entry, and whose entry is written twice.
- An invariant that is false after the first call, and one that needs three calls.
- A claim that is false only for a number near 2^64 or 2^256.
- The value in `unknowable` is a constant.

## Acceptance Criteria
1. `verum-interp` exits with 4 on `hs/t/n/verum_invariant_enforce.verum`, and all other tests of the interpreter and the differential check are unchanged. Not met if it exits with 0.
2. On fixed seeds the check notices `block-time` in 0.1.15 and `invariant-claims` in 0.1.14. Not met if either run is green.
3. The recorded evidence has at least one `FALSE_PROOF` for each patch, `reduce-order`, `map-capture` and `unknowable`, and none for the interpreter's three kinds with the unpatched build. Not met if a patch goes unnoticed.
4. `--self-test` passes, with every row of Negative Cases. Not met if removing the handling of a row leaves it green.
5. The current compiler has no `FALSE_PROOF` on the seeds of CI, or each one is corrected first. Not met if a known failure is listed as allowed.
6. Each kind has at least 20 programs with a false claim on the seeds of CI.
7. The step takes less than 5 minutes in CI.
8. The documents say that green does not mean that the verifier is sound, and which constructs are not covered.
9. `git diff main -- hs/src hs/smt2 hs/rsh` is empty.

## Validation Commands
```bash
scripts/check-verum-false-claims.py --self-test
scripts/check-verum-false-claims.py 1 260 out
REACHC=/path/to/reachc-0.1.15/bin/reachc scripts/check-verum-false-claims.py 1 260 out-old   # must fail
scripts/check-goldens.py verumInterp
scripts/check-verum-regressions.py
scripts/check-verum-differential.sh --self-test
scripts/check-verum-differential.sh out-differential
scripts/verum-correspondence.py --self-test
git diff --exit-code main -- hs/src hs/smt2 hs/rsh
```

## Work Breakdown
**Complexity**: M — 7 steps, 5 new files or groups of files, 2 subsystems (the interpreter, and the test scripts with CI), no migration, and no new external tool.
**Recommended tickets**: 4
**Project**: Verum: random false claims

| # | Title | Type | Scope | Domain | Priority | Depends On | AC |
|---|---|---|---|---|---|---|---|
| 1 | Treat a failed check in an invariant as a false claim in the interpreter | bug | Step 1: the interpreter, its test and the regression case | backend | 2 | — | 1 |
| 2 | Generate protocols with false claims and check that the verifier refuses them | feature | Steps 2, 3 and 4 without the patches: a script to run by hand, with its self-test | python | 2 | 1 | 2, 4, 9 |
| 3 | Record the experiment, with one patch for each earlier fault | chore | Steps 4 (the patches) and 5: the evidence | docs | 3 | 2 | 3, 8, 9 |
| 4 | Run the false-claim check in CI | chore | Steps 6 and 7 | ci-cd | 2 | 2 | 5, 6, 7, 8 |

## Notes
- **Kinds of evidence**: the table of the prototype is a test on a few hundred programs. The rule for the first false claim is an argument, given above, and not a proof. The scratch build switched off parts of three corrections. It is not the compiler as it was before them.
- **Not covered**: tokens, `within`, `fork`, several participants, `muldiv`, narrowing conversions, `Map.count`, arrays, seconds, Algorand, and programs in `.rsh`. `Map.size` is not supported by the interpreter.
- **`secrets` finds only what follows from published values.** A leak through what a program does, or through a hash of a value that is easy to guess, is not made.
- **Shared parts**: the parser is common to both sides, and the interpreter has the same authors as the compiler.
- **`reduce-order` was noticed in only 5 of 58 programs.** If the number is as low with the real generator, make more of these reductions write to one map from two accounts.
- **Relation to [the decision about Rust](verifier-rust-rewrite-decision.md)**: this is the work that it recommends to do first.
