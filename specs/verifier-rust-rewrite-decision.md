# Feature: Decide on a Rust rewrite of the verifier, and check Z3's answers with a second solver

Status on 2026-12-28: **proposed**. Nothing here is implemented.

## Feature Description
The question was: what would it take to rewrite the verifier (`hs/src/Reach/Verify/`, Haskell driving Z3) in Rust, and would it bring a benefit?

**Recommendation: do not rewrite it.**
A port would cost the most dangerous code in the repository a full re-review, and would address neither the faults that the verifier has had nor the time it takes.
Rust would also not replace Z3: Z3 decides the claims, and the Haskell code only states them.

What a rewrite might be hoped to give is an independent opinion.
A small part of that is available now, without touching the verifier: replay the queries that `reachc` already writes in a second solver, cvc5.
This plan records the decision and adds that check.

### Would Rust have prevented the faults?
No.
[`regressions.json`](../research/verum/assurance/regressions.json) has 16 entries: 13 corrected faults and 3 standing properties.
Each of the 13 is a mistake of logic that Rust's type system and borrow checker accept: a claim that was not made, an assumption that was too strong, or something dropped in lowering.

| Where the correction was made | Entries |
|---|---|
| `Verify/`, alone or together with `Optimize.hs`, `Linearize.hs` or `Eval/Core.hs` (9) | `branch-range`, `narrowing`, `reduce-order`, `muldiv-product`, `invariant-claims`, `map-capture`, `block-time`, `literal-identity`, `unknowable` |
| Outside `Verify/` (4) | `constant-arithmetic` (`Eval/Core.hs`, `Optimize.hs`), `who-may-call`, `dropped-refinement`, `silent-replacement` (`Verum/`) |

A faithful port copies any fault that is still unknown.
A port that is not faithful adds new ones.
None of the 13 was a wrong answer from Z3, so **the second solver would not have caught them either**. It removes a different, so far theoretical, risk.

### Would Rust make it faster?
Hardly.
The measurements use `reachc` 0.1.17, Z3 4.12.5, `--sol --no-smt-cache`, on an Apple silicon Mac.
"Encoding" is the life of a stand-in solver that answers `unsat` at once.
It covers the Haskell encoder, the pipe and the stand-in itself, so it is an upper bound on what a faster encoder could save.
Each cell is the range of two runs, unless it says otherwise.

| Program | Solver queries | Whole compile, s | Z3 CPU, s | Encoding, s |
|---|---|---|---|---|
| `escrow-verum` | 7 | 0.80–0.81 | 0.04 | 0.01–0.02 |
| `verum/merchant-treasury` | 37 | 0.73–0.87 | 0.12–0.15 | 0.03 |
| `verum/10-multisig-treasury` | 73 | 1.04–1.40 | 0.22–0.35 | 0.06–0.08 |
| `verum/13-token-vault` | 253 | 2.03–2.65 | 1.08–1.40 | 0.20 |
| `verified-tictactoe` | 97 | 2.04–2.26 | 0.30–0.38 | 0.09 |
| `verified-erc721` | 466 | 3.54–4.57 | 1.62–2.16 | 0.37–0.60 |
| `pq-authority-account` | 44 | 5.86–6.47 | 1.05–1.06 | 0.40–0.56 |
| `pq-authority-account/verifier.rsh` | 191 | 212 (one run) | 188 | 25.4–25.6 |

`pq-authority-account` exits with 1 (`RETH0002`) after its proofs succeed, because of a Solidity build step that comes after verification. Its timings are still of the whole verification.
The long run of `verifier.rsh` shared the computer with other work, so its times are approximate.

Encoding is at most about 13% of the compile in every row.
In the longest, `verifier.rsh`, Z3 uses 188 of 212 seconds, and at most 26 could be saved by an encoder that takes no time at all.
About 7 of those 26 are the stand-in's own CPU time.
That run sends a million lines to the solver, and waits for `success` after each.
If those seconds ever matter, sending fewer lines or not waiting is the first thing to measure, and needs no new language.

### What would a rewrite take?
| Part | Size | Why it is hard |
|---|---|---|
| `Verify/` and `Verify.hs` | 3,643 lines, of which `SMT.hs` 2,506 and `Knowledge.hs` 596 | Every line decides what is claimed or assumed. It needs human review as R3 |
| The input, `LLProg` | About 140 constructors in ten types (`DLExpr` 37, `PrimOp` 45) | No JSON or binary form of `LLProg` exists; only parts such as `DLType` have one. The exporter and the reader become part of the trusted base, and each language change must be made in both |
| Passes that the verifier calls | `UnrollLoops`, `Optimize`, `Freshen`, `AddCounts`, `CollectTypes`: 2,841 lines | The backends use some of them too. They would be exported after the fact, or exist twice and drift |
| Output | 146 goldens have a counterexample and 838 a theorem count, besides `verify.json` and the diagnostics | The text, the traces and the source lines must stay the same |
| Delivery | A Rust toolchain in CI, releases, installer and Docker | The compiler would still be Haskell, so this is in addition to stack |

There is one good thing for a port: `verify.json` has a digest of every query, `vr_queries`.
Equal digests on all programs would show that a port asks Z3 exactly the same.
That proves that the port is the same, not that either is right.

By the sizing rubric this is **XL**: it crosses the verifier, the optimizer, the IR and the release process.
It would need specs of its own: (1) export `LLProg`; (2) port `Knowledge.hs`; (3) port the encoder; (4) run both and refuse on any difference; (5) switch.
Stages 1 to 4 bring users nothing, and stage 5 removes the comparison that made it safe.

### When to reconsider
- A measured workload spends most of its time in encoding, and profiling the Haskell has not helped.
- Maintenance in Haskell stops being possible, for example because GHC 9.6.7 can no longer be built on a supported platform. Then the question is the whole compiler, not only the verifier.
- Someone writes a **second encoder from the language's semantics, not from `SMT.hs`**, to run beside the first. That could catch faults in the encoding. Its value is independence, and the language is secondary: the Lean model is a nearer starting point than a new Rust code base.

For Rust *users*, [`reach-sol-rust-crate.md`](reach-sol-rust-crate.md) already specifies a crate that calls the compiler. It does not need this rewrite.

## User Story
As a maintainer responsible for the soundness of the verifier
I want a recorded decision with evidence, and Z3's answers checked by a solver that shares no code with it
So that effort goes to risks that exist, and a wrong `unsat` from Z3 cannot go unnoticed in CI

## Problem Statement
There is no recorded answer to "should this be Rust?", so the question will return.
Z3 is in the trusted base ([compiler-correctness.md](../research/verum/compiler-correctness.md)), and nothing checks it: `reachc --reproduce` runs the same Z3 twice.

## Solution Statement
1. Record the decision, the measurements and the conditions for reopening it.
2. Add `scripts/check-second-solver.py`. It compiles programs with `--no-smt-cache --intermediate-files`, reads the `*.smt` transcripts that `reachc` already writes, asks cvc5 the same questions, and fails if the two contradict each other.
3. Run it in CI on the Verum playground and its rejected variants.

A prototype was run on 2026-12-28 with cvc5 1.5.0:

| Program | Checks | Result |
|---|---|---|
| `escrow-verum`, `merchant-treasury`, `10-multisig-treasury` | 117 | cvc5 also says `unsat` to all |
| `merchant-treasury/rejected-overspend` | 35 | the same 32 `unsat` and 3 `sat` |
| `13-token-vault`, `verified-erc721` | 719 | cvc5 also says `unsat` to all, after the rewrite below |
| `rejected-overspend`, with a false Z3 that always says `unsat` | 35 | cvc5 contradicts exactly the 3 false claims |

The replay of each took under a second.
One form needs a rewrite: Z3 accepts `(= m ((as const (Array K V)) v))` where `v` is not a literal value, and cvc5 refuses it.
`(forall ((k K)) (= (select m k) v))` means the same.

## Relevant Files
- `hs/src/Reach/Verify/SMT.hs`: **read only**. `newFileLogger` writes the transcript, and `newSolverSet` decides on retries and fresh solvers.
- `hs/src/Reach/VerifyReport.hs`: read only. `vr_obligations` lists each claim, with `by` and `count`.
- `scripts/check-verum-regressions.py`: the pattern to follow, for a Python check with a stand-in `z3` and separate exit codes for failures and missing tools.
- `scripts/check-verum-playground.sh`: which playground programs exist and which must be refused.
- `DEPS`, `.github/actions/provers/action.yml`: pinned solver versions and checksums.
- `.github/workflows/ci.yml`: job `verum-semantics`.
- `research/verum/compiler-correctness.md`, `research/verum/README.md`, `AGENTS.md`: documentation of the trusted base and the commands.

### New Files
- `research/verum/design-decisions/0002-verifier-stays-in-haskell.md`: the decision.
- `scripts/check-second-solver.py`: the check, with `--self-test`.

## Contract
**Risk**: R2 — if the check passes when it compared nothing, or hides a contradiction, people will trust Z3's answers for a reason that does not exist. It cannot change what `reachc` accepts or emits. `DEPS` and the workflows are rated Medium, so the floor is R1. Any change under `hs/src/Reach/Verify/` or `hs/smt2/` would be R3 and is out of scope.

**Invariants**:
- I1. A claim that Z3 answers `unsat` and cvc5 `sat`, or the reverse, makes the check fail and is named: program, number of the query, both answers.
- I2. For each program, the number of claims compared equals the sum of `count` over the obligations in `verify.json` whose `by` is `solver`. Otherwise the program was not checked.
- I3. The replay asks what the transcript asks. The only rewrites are `check-sat-using` to `check-sat`, and the constant array above.
- I4. The check never changes a verdict, an artifact or the SMT cache of `reachc`.
- I5. "Not confirmed" (cvc5 `unknown`) is counted and printed, and never added to the agreements.

**Refusals**:
- A command that cvc5 does not accept, or a line that the script cannot read: the program is reported as not checked, exit 3. The command is never skipped.
- No transcript, or one without queries although the report has claims `by` `solver`: not checked, exit 3.
- cvc5 missing, or not the version in `DEPS`: exit 3 before anything is compiled.
- Claims answered from the cache (`by` is `cache`): not checked, exit 3. The script passes `--no-smt-cache` itself.

**Failure behaviour**: each query has a time limit, and so has each program. When cvc5 is stopped or crashes, that program is "not checked", and the others go on. Contradictions already found are still reported, and exit 1 wins over exit 3. All files are in a new temporary folder.

**Simpler alternative rejected**:
- *Only record the decision.* It meets the request, but leaves Z3 unchecked although the check is now known to be cheap. Ticket 1 can still be merged alone.
- *`reachc --reproduce`.* It repeats a wrong answer of the same Z3.
- *A second solver inside `reachc`.* It would change the verifier (R3), and every user would have to install cvc5.
- *Proof certificates from Z3 or cvc5.* Stronger, but they need a checker for arithmetic, arrays and datatypes, and the encoding would still be trusted.

## Implementation Plan
### Phase 1: Foundation
Record the decision. Pin cvc5.

### Phase 2: Core Implementation
Write the check and its self-test.

### Phase 3: Integration
Run it in CI, and say in the documents what it shows and what it does not.

## Step by Step Tasks
IMPORTANT: Execute every step in order, top to bottom.

### 1. Record the decision
- Write `0002-verifier-stays-in-haskell.md` in the form of `0001-structured-diagnostics.md`: context, decision, the tables above, consequences, and the conditions for reopening it.
- Link it from `research/verum/README.md`.

### 2. Pin cvc5
- Add `CVC5_VERSION=1.5.0` and the checksums to `DEPS`. GitHub gives these for release `cvc5-1.5.0`; compare them with the files as downloaded:
  - `cvc5-Linux-x86_64-static.zip`: `1627d6a1debbb64d1f7ae3659233d8e14e1ac53db22c1f4e5663da8972ddd6a6`
  - `cvc5-macOS-arm64-static.zip`: `6958a0816f2dffda05ba1fa576e4614fceeaf58651132c5e5100860f304694de`
- Use the plain `static` files, not `static-gpl`.
- Install it in the CI job that needs it, as `elan` is, and not in `provers`, which every job uses. It is a tool for testing: neither the installer nor a release includes it.

### 3. Write `scripts/check-second-solver.py`
- Standard library only. Run the `cvc5` program with `--incremental` and a limit per query; the prototype used the Python package, so first repeat its table with the program.
- Compile each program in a temporary folder with `--sol --disable-reporting --no-smt-cache --intermediate-files`. A refused program is still checked, since its transcript has the claims that were proved.
- Read the transcript. An answer is a line that starts with `;;`; ` ;; {` and ` ;; }` mark scopes.
- Treat retries as one claim. When Z3 says `unknown`, `newSolverSet` asks again with a longer limit, and then in a fresh solver with a transcript of its own (`*.smt.<n>`). The answer that counts is the last one.
- Compare, apply I1 to I5, print one line per program and a total. Exit 0, 1, 2 or 3, as `check-verum-regressions.py` does.
- Check several programs at a time, with a limit from `JOBS`.

### 4. Write `--self-test`
- One case for each invariant and refusal, listed under Negative Cases.
- The main one puts a `z3` that always answers `unsat` on `PATH` and compiles `rejected-overspend.verum`. The check must report 3 contradictions.

### 5. Run it in CI and document it
- Add a step to `verum-semantics` in `ci.yml`: the self-test first, then the playground, its rejected variants, `escrow-verum` and `verified-erc721`.
- Add the commands to `AGENTS.md`.
- In `compiler-correctness.md`, say that Z3's answers for these programs are confirmed by a second solver, and that the encoding is not.

### 6. Validate
- Run every command under Validation Commands. Ask for a review by someone who did not write the script, with the invariants and not the conclusions.

## Testing Strategy
### Unit Tests
In `--self-test`, on short transcripts written in the script: reading answers and scopes, joining retries, and the constant array rewrite with nested types and values.

### Integration Tests
The playground with the real `reachc`, `z3` and `cvc5`. The numbers for the six programs above must be those of the prototype.

### Negative Cases
| Contract | Try | Must happen |
|---|---|---|
| I1 | A `z3` that always answers `unsat`, on `rejected-overspend.verum` | 3 contradictions, exit 1 |
| I1 | A transcript with `sat` for a claim that is `unsat` | 1 contradiction, exit 1 |
| I2 | Remove one query from a transcript | not checked, exit 3 |
| I3 | A constant array in a form that the rewrite does not know | not checked, exit 3, with the command shown |
| I4 | Compare the hashes of the program's folder and the SMT cache before and after | no change |
| I5 | A `cvc5` that always answers `unknown` | 0 agreements, all "not confirmed"; exit 3 |
| Refusal | No `cvc5` on `PATH`, or another version | exit 3, nothing compiled |
| Refusal | An empty transcript | not checked, exit 3 |
| Failure | A `cvc5` that stops half way | that program not checked, the others compared |

### Edge Cases
- `isPossible` claims, where `sat` is the good answer: answers are compared, not judged.
- A program with several apps, so several transcripts.
- A program whose claims are all settled by simplification: nothing to compare, and said so.

## Acceptance Criteria
1. The decision record is linked from `research/verum/README.md`, and has the measurements, the cost and at least three conditions for reopening it. Not met if a reader cannot tell what evidence would change the decision.
2. `scripts/check-second-solver.py --self-test` passes, with every row of Negative Cases. Not met if removing the handling of any row leaves it green.
3. On the six programs above, the check compares 871 claims with no contradiction. Not met with any other number, unless the program or the encoder changed.
4. CI runs the self-test and the check on each pull request that builds the compiler. Not met if a missing cvc5 leaves the job green.
5. The step takes less than 5 minutes in CI. Not met if the log shows more.
6. `git diff main -- hs/` is empty.
7. `compiler-correctness.md` says that the encoding stays trusted, and that no recorded fault was of the kind that this check finds.

## Validation Commands
```bash
scripts/check-second-solver.py --self-test
scripts/check-second-solver.py examples/escrow-verum/index.verum examples/verum/merchant-treasury/index.verum \
  examples/verum/merchant-treasury/rejected-overspend.verum examples/verum/10-multisig-treasury/index.verum \
  examples/verum/13-token-vault/index.verum examples/verified-erc721/index.rsh
scripts/check-second-solver.py            # what CI runs
scripts/check-verum-regressions.py
scripts/check-verum-playground.sh out
scripts/check-goldens.py                  # no golden may change
git diff --exit-code main -- hs/
```

## Work Breakdown
**Complexity**: M — 6 steps, 2 new files, 2 subsystems (tests with CI, and `DEPS`), and one external tool, used only for testing. The rewrite itself would be XL, and is not planned here.
**Recommended tickets**: 3
**Project**: Verifier: decision on Rust, and a second solver

| # | Title | Type | Scope | Domain | Priority | Depends On | AC |
|---|---|---|---|---|---|---|---|
| 1 | Record the decision to keep the verifier in Haskell | chore | Step 1: the decision record and its link | docs | 3 | — | 1 |
| 2 | Compare Z3's answers with cvc5 | feature | Steps 2 (the pin), 3 and 4: a script that works on a developer's computer | python | 3 | — | 2, 3, 6 |
| 3 | Run the second solver in CI and document what it shows | chore | Steps 2 (install in CI), 5 and 6 | ci-cd | 3 | 2 | 4, 5, 6, 7 |

## Notes
- **What would address the faults that did occur** is trying to prove false claims. The first three were found that way by hand, and the last by random programs on their first run. `scripts/verum_functions.py` makes functions on two numbers, with no steps, maps, loops or time; five of the 13 faults were about those (`reduce-order`, `map-capture`, `invariant-claims`, `block-time`, `unknowable`). Extending it, with the reference interpreter as the judge, is worth more than either Rust or cvc5. [Its spec](verum-false-claims.md) has a prototype that notices all five. It should be done before tickets 2 and 3.
- **Kinds of evidence here**: the timings are measurements on one computer; the cvc5 table is a test of six programs; the causes of the faults come from reading `regressions.json` and the files that each fix changed. Nothing here is a proof.
- **Not verified**: cvc5 on Linux, the `cvc5` program instead of its Python package, other examples, and programs on which Z3 needs retries.
- **No new library.** cvc5 is a program for tests only; its version goes in `DEPS`.
