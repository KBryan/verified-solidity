# Feature: compare whole Verum programs with their contracts, and record the evidence

Status on 2026-12-25: milestones 1 to 5 and the coverage of milestone 7 are implemented on `research/verum-compiler-assurance`, and wait for review. [Results](../research/verum/assurance/README.md).
It continues [the reference interpreter](verum-reference-interpreter.md), which is merged.

## Feature Description

The long-term aim is semantic preservation: if the verifier proves a property of a Verum program, the emitted contract has it.
Nobody has proved that, and this work does not either.
It extends the evidence for it, from part of the playground to all of it, and makes each result something that another person can repeat.

The whole programme has ten milestones, and is too large for one spec.
This one covers the first delivery, milestones 1 to 4, and the protocol coverage of milestone 7.
[Later milestones](#later-milestones) each get their own.

## User Story

As someone who relies on "it verified"
I want every kind of step in a Verum program compared with what its contract does
So that a mistake in the compiler is found by a test, with a short sequence of calls that shows it

## Problem Statement

The merged prototype runs 7 programs. It does not support time limits, later steps by participants, `call`, `loop`, `fork`, tokens, commitments or events.
So the escrow, the auction, both games, the shop, the vault and the agents are compared only with contracts written by hand.
The comparison is made inside Solidity, which leaves a line of text when it fails: nothing that a program can read, shrink or run again.
It does not run in CI.

## Solution Statement

- **One interpreter, extended.** A protocol is run as a set of steps that may happen next, each with a rule on who, when and how much. That covers every kind of step in the same way.
- **The contract only reports.** The Foundry test makes the calls and writes down what happened. A script compares, classifies, shortens and reports.
- **One trace format** for what must happen, for regression cases and for disagreements, so any of them can be replayed.

## Relevant Files

- `hs/app/verum-interp/` - the interpreter, the choice of calls and the encoding of traces
- `hs/test/Reach/Test_VerumInterp.hs` - its unit tests, with values worked out by hand
- `examples/verum/foundry-test/replay/Replay.sol` - makes the calls on the emitted contract
- `scripts/check-verum-interpreter.sh` - the prototype's script, replaced by the one below
- `examples/verum/`, `docs/src/guide/verum-reference/`, `research/verum/evaluation/requirements.md` - the programs, and what they should do
- `.github/workflows/ci.yml`, `.github/actions/compiler` - CI
- `research/verum/compiler-correctness.md`, `capability-matrix.md`, `AGENTS.md` - what is claimed

### New Files

- `scripts/check-verum-differential.sh`, `scripts/verum-differential.py` - the comparison
- `research/verum/assurance/README.md`, `baseline.md`, `reference-interpreter.md`, `differential-testing.md`
- `research/verum/evidence/differential/` - the recorded run, and regression cases

## Contract

**Risk**: R1. It adds a test tool, and no compiler file, verifier file or emitted contract changes. The worst consequence is false confidence, so the invariants are about that. A correction to the compiler that a disagreement calls for is R3, and goes in a pull request of its own.

**Invariants**

1. The interpreter imports only Verum's lexer, parser and syntax tree. A test reads its imports.
2. Something unsupported is refused by name, with its line. It is never skipped, and never counted as agreement.
3. A failure of a tool is never agreement: a missing, short or empty result fails the run.
4. No program counts as compared unless each of its functions and steps was accepted at least once.
5. The same seed gives the same calls, and a recorded case can be run alone.
6. Nothing is weakened to make the two sides agree.
7. What the contract does is read from the EVM, and never from the interpreter.

**Refusals**: a program that the compiler refuses, one that uses something unsupported, an unknown program name, and a malformed case. Each has its own status and stops before any comparison.

**Failure behaviour**: results are written per program. If a tool stops half way, the program is reported as an infrastructure failure and the exit code is not 0.

**Simpler alternative rejected**: adding programs to the prototype without changing its structure. It runs one publication followed by one endless `reduce`, so a step by a second participant has no place in it.

## Implementation Plan

### Phase 1: Foundation
Record the baseline: versions, results of every existing check, assumptions and limits.

### Phase 2: Core Implementation
Generalise the interpreter to steps, time, tokens, commitments and events. Write traces.

### Phase 3: Integration
Compare, classify, shorten and replay. Then CI and documents.

## Step by Step Tasks

### 1. Record the baseline
- Run every existing check on the unmodified commit, and write `baseline.md`.

### 2. Extend the interpreter
- Steps with limits on who and when; `closeTo`; `call`, `loop`, `fork`; tokens, commitments, `makeEnum`, `Bytes`, events; the end of a program.
- Unit tests from the language reference and the requirements.

### 3. Write traces, and read them back
- Structured outcomes for refused, unsupported and false claims.

### 4. Report from the EVM, and compare outside it
- `Replay.sol` records. The script compares and classifies.

### 5. Shorten and replay
- Remove calls while the disagreement stays. Save the case. Run one case alone.

### 6. Check the check
- Tampered results, missing results, refused programs and unsupported programs must each get their own status.
- Put mistakes in a scratch copy of the lowering, and report which are found.

### 7. CI and documents
- Fixed seeds and recorded cases on each pull request; more sequences on a schedule.

### 8. Run the Validation Commands

## Testing Strategy

### Unit Tests
`Test_VerumInterp.hs`: expressions, steps in and out of order, both sides of each deadline, who may run `closeTo`, wrong commitments, token allowances, money left at the end, and a trace that is read back.

### Integration Tests
All programs of the playground, and the two test programs, against their emitted contracts.

### Negative Cases

| Case | Must happen |
|---|---|
| An import of the lowering | the unit test fails |
| An unsupported construct | status `unsupported`, with its line; no calls |
| `forge` fails, or writes too few results | status `infrastructure`; not 0 |
| A step that is never accepted | failure |
| A recorded result that is changed | `disagreement`, naming the field |
| A program that does not verify | status `rejected-by-verifier`; no calls |

### Edge Cases
The block before a deadline, the deadline and the block after; amounts of 0 and `UInt.max`; a call after the program has ended; an old step sent again; an account that is several participants.

## Acceptance Criteria

1. `baseline.md` separates what was run for it from what was recorded before.
2. All 14 programs of the playground and both test programs agree with their contracts, or each disagreement is reported with a short case.
3. The merchant treasury can be run from source to comparison with one command, and the result has the seed and every version.
4. A mistake put in the lowering of a time limit, of `closeTo` and of a token payment is found, or reported as not found.
5. Each negative case above has a test that runs in CI.
6. CI replays fixed seeds and recorded cases, and counts nothing skipped or unsupported as passed.
7. No compiler file and no golden changes.

## Validation Commands

- `cd hs && make expand && stack build --fast --test --no-run-tests reach`
- `scripts/check-verum-differential.sh --self-test`
- `scripts/check-verum-differential.sh`
- `scripts/check-verum-playground.sh`
- `scripts/check-goldens.py`
- `make sh-lint`

## Work Breakdown

**Complexity**: L - 8 steps, 8 new files, two areas (a test tool, and CI), no migration. The programme as a whole is XL, which is why it is split.
**Recommended tickets**: 4
**Project**: Verum compiler assurance

| # | Title | Type | Scope | Domain | Priority | Depends On | AC |
|---|---|---|---|---|---|---|---|
| 1 | Record the assurance baseline | chore | 1: `baseline.md` | docs | 2 | — | 1 |
| 2 | Run every playground program in the reference interpreter | feature | 2, 3: the interpreter and its traces | backend | 2 | 1 | 2, 7 |
| 3 | Compare, classify, shorten and replay | feature | 4, 5, 6: the script and its self-test | backend | 2 | 2 | 2, 3, 4, 5 |
| 4 | Run the comparison in CI, and document it | chore | 7, 8 | ci-cd | 3 | 3 | 5, 6 |

## Later milestones

| Milestone | Why it is separate |
|---|---|
| 5. Regression suite of verifier corrections | Independent of this work. Done since: [regression matrix](../research/verum/assurance/regression-matrix.md) |
| 6. Reproducing a verification report | Changes the compiler and a public format. Done since: [what was measured](../research/verum/assurance/reproducibility.md) |
| 8. Formal semantics, and Lean | Begun: [Verum Core](verum-core-semantics.md), a research compiler and two protocols. The lowering is [open](../research/verum/formal/open-obligations.md) |
| 9. `verum` command, and evaluation of agents | A user-facing interface; paid model runs need permission |
| 10. TLA+ | TLC is not installed here |

## Notes

- The earlier spec left the comparison out of CI until its running time was known. This one adds it.
- No new library.
