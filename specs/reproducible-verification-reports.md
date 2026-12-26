# Feature: repeat a verification from its report

Status on 2026-12-26: **approved**, with the recommendations under [Decisions](#decisions). Ticket 1 is merged (#138). Ticket 2 is merged (#151). Ticket 3 is merged (#160). Ticket 4 is merged (#168). Ticket 5 is implemented, and waits for review.
This is milestone 6 of [Verum compiler assurance](verum-compiler-assurance.md). It applies to `.rsh`, `.rmo` and `.verum` programs alike.

## Feature Description

`verify.json` says that a program verified. It does not say exactly which files, with which options, or which claims.
This feature adds that, and a command that reads a report, verifies the program again without the cache, and says whether the result is the same.

What is proved and what is emitted do not change.

Three things are easily confused, and the documentation will keep them apart:

| Term | Meaning | After this work |
|---|---|---|
| Verification report | What one run of the compiler says it did. Anyone can edit the file | Yes, with more in it |
| Reproducible result | Someone else can run it again and get the same | Yes, for the same tools |
| Proof certificate | A small independent program can check it, without trusting the compiler or Z3 | **No.** Nothing here is one, and nothing may call it one |

## User Story

As someone about to rely on a contract that another person verified
I want to repeat the verification from the report and the source
So that I trust a run of my own, and not a file that I was sent

## Problem Statement

Observed with `reachc` 0.1.14 at `6399703`, on one Mac:

| Observation | Consequence |
|---|---|
| The report names the source by path only, and does not mention imports or companion files | It fits any later version of the file |
| `--verify-timeout 1` and the default of 120000 give the same bytes for `merchant-treasury` | The options cannot be read from the report |
| It has counts, and describes only the claims that failed | Two different sets of 49 claims look alike |
| It does not name the version of `solc` for the program itself, or its settings | The bytecode cannot be made again with certainty |
| It has no digest of the Solidity, ABI or bytecode | It does not say which contract it is about |
| It has no version of its own format | A reader cannot tell an old report from a damaged one |

What already works, and is kept:

- `vr_compiler`, `vr_solver` and `vr_cache` name the compiler, the solver and the use of the cache.
- `--no-smt-cache` neither reads nor writes the cache, and a test plants a false answer to show it. **No new cache option is needed.**
- `errors.json` has a `schemaVersion` and the SHA-256 of its `.sol`. This work follows that style.
- `verify.json` is written last, so its presence with `vr_verified: true` means that the other files are complete.

### Is it repeatable at all?

Mostly, and I measured where it is not. Each row compares runs with `--no-smt-cache`:

| Compared | Result |
|---|---|
| Two runs from the same folder: `merchant-treasury`, and `rejected-overspend`, which fails | every file the same, byte for byte |
| Everything sent to Z3, in two runs each of `merchant-treasury`, `operations`, `13-token-vault` and `rejected-overspend` | the same bytes |
| The same for `merchant-treasury` with 1 thread and with 15 | the same bytes |
| The same for `merchant-treasury` copied to another folder | the same bytes |
| Its Solidity, from the other folder | **different**: comments in it hold the path of the source |
| The bytecode of those two Solidity files, from `solc` with settings close to the compiler's | the same |

So what Z3 is asked can have a digest that does not depend on the folder. The Solidity can be compared only if the program is compiled from the same relative path.
Not measured: another operating system, a program with imports, and a claim close to the time limit. The [acceptance criteria](#acceptance-criteria) cover the first two.

## Solution Statement

### 1. New fields

All are additions. No field is renamed, removed or changed in meaning, so existing readers keep working.

| Field | Content |
|---|---|
| `vr_schemaVersion` | `"1.0"`. Adding a field keeps it; renaming, removing or changing one does not. Reports without it are older |
| `vr_inputs` | Each file read: `path`, `sha256`, and `role`: `source`, `import`, `package` or `companion` |
| `vr_options` | `source` (relative to the working directory, or `null` if outside it), `sol`, `exports`, `verifyTimeout`, `verifyFailOnce`, `companionCheck`, `companionNoSolver`, `threads` |
| `vr_solc` | `version` in full, with its commit, and the `settings` that were used |
| `vr_outputs` | `file` and `sha256` of the Solidity, ABI, error table and copies of companions, and the `sha256` of the creation code. `null` if the program did not verify |
| `vr_obligations` | The claims, as below |
| `vr_queries` | `sha256` of what the solver was asked, as below |

Details that matter:

- **Digests are of the bytes the compiler used**, and not of a second read of the file, which could have changed.
- **`path` is relative to the folder of the program.** A package is named by its import, with the commit. An absolute path would reveal a home folder and mean nothing elsewhere.
- **Companion Solidity can import other files**, which only `solc` sees. Its output lists every source, so the list comes from there.
- **The settings of `solc` are those that worked.** The compiler tries up to three sets, from the most optimised to none.
- **The creation code is the compiler's own.** Someone who deploys with Foundry gets other bytecode if its settings differ. The guide has to say so.
- The standard library is part of the compiler, so `vr_compiler` covers it.

### 2. The claims

`vr_obligations` lists every claim, also those that were proved. For example (the shape is proposed, not produced yet):

```json
{ "kind": "assert", "message": "only the merchant spends", "at": "./index.verum:25:11:application",
  "mode": "generic connector: NO participants are honest",
  "status": "proved", "by": "solver", "count": 1 }
```

- `status` is `proved`, `failed` or `undecided`. A timeout is `undecided`, and never `proved`.
- `by` says how a claim was settled:

| `by` | Meaning |
|---|---|
| `solver` | Z3 answered in this run |
| `cache` | an earlier answer was reused |
| `weaker-mode` | proved with nobody honest, so also true with everybody honest |
| `simplification` | the optimiser found it true, and Z3 was not asked |
| `knowledge` | the verifier's own search of who can learn a value settled an `unknowable` claim, without Z3 |

`knowledge` was not in the approved text, which overlooked these claims: they are counted, and no other value is true of them.

- **Claims that agree in everything are one entry with a `count`.** An unrolled loop makes thousands of them.
- `simplification` has only a count today, without a place in the source. The entry says so with `"at": null`; giving it one is separate work.
- The counts must add up to `vr_succeeded`, `vr_failed` and `vr_timedOut`. A test checks that.

### 3. The digest of the queries

A list of messages and lines does not show that a claim *means* the same. If a compiler states it in a weaker way, the list looks the same.

`vr_queries.sha256` covers every declaration, assumption and question given to the solver, in order.
It is taken where the verifier hands them over, before the retries with longer limits, so that a slow computer does not change it.
It is the strongest evidence that two runs proved the same thing, and it shows a change in the encoding even if the compiler's commit is unknown.

It does not say that the encoding is right.

### 4. The command

```cmd
$ reachc --reproduce index.main.verify.json
$ scripts/reach-sol --reproduce index.main.verify.json
```

It is run from the folder that the first run was started in; `--root DIR` names another. It:

1. reads the report, and refuses one it does not understand;
2. compares the digests of the files, and the versions of `reachc`, Z3 and `solc`;
3. runs the same `reachc` as a new process into a temporary folder, with the recorded options and `--no-smt-cache`;
4. compares the two reports, and prints what differs. `-o DIR` also writes `reproduction.json` there.

| Exit | Outcome | When |
|---|---|---|
| 0 | `reproduced` | Everything compared is the same |
| 1 | `different` | It ran, and something differs. Each difference is named |
| 2 | `not-compared` | A file is missing or changed, a tool has another version, the report is too old, or a tool failed |

- **0 does not mean verified.** A report of a failure can be reproduced as well. The first line says both, for example `reproduced: verified, 49 claims`.
- **`not-compared` is never success**, and never says that the report is wrong.
- **A claim that was proved and is now undecided is `different`**, with a message that says the solver gave up, not that the claim is false.
- **An unknown build is stated.** `commit` is `null` for a compiler that is not a release. The comparison goes on, and the outcome says that only the version was compared.
- The version of `solc` ends with the platform, such as `Darwin.appleclang`, which is not compared.
- Not compared, because they may differ: `vr_cache`, `threads`, and whether `by` is `solver` or `cache`.
- Another counterexample for the same failure is only noted, because which one a solver finds proves nothing. This was not in the approved text.

### 5. A schema

`docs/src/guide/verified-solidity/verify.schema.json`, a JSON Schema that describes the fields above and the existing ones.
A Haskell test checks real reports against it, with a small checker for the few keywords the schema uses. It fails on a keyword it does not know, so the schema cannot promise more than is tested.

## Relevant Files

- `hs/src/Reach/VerifyReport.hs` - the report, and what is collected for it
- `hs/src/Reach/Verify/SMT.hs` - `verify1` and `verify1r` settle each claim; `newSolverSet` hands over the queries. **High risk**
- `hs/src/Reach/Verify.hs` - adds the claims that the optimiser removed. **High risk**
- `hs/src/Reach/Compiler.hs` - `mkCompileProg` writes the report last, after the connector returns the bytecode
- `hs/src/Reach/Parser.hs`, `PackageImport.hs` - read the program, its imports and packages
- `hs/src/Reach/Connector/ETH_solc.hs`, `ETH_SolCheck.hs` - settings of `solc`, and companion files. **High risk**
- `hs/src/Reach/CommandLine.hs`, `hs/app/reachc/Main.hs`, `scripts/reach-sol` - the command
- `hs/src/Reach/BuildInfo.hs`, `Tools.hs` - versions
- `hs/test/Reach/Test_VerifyReport.hs`, `Test_SmtCache.hs` - lock the fields and the behaviour of the cache
- `scripts/verum-testnet.sh`, `scripts/check-verified-examples.sh` - read the report today
- `docs/src/guide/verified-solidity/index.md`, `docs/src/tool/index.md`, `docs/src/changelog/index.md` - describe it

### New Files

- `hs/src/Reach/Reproduce.hs` - read, run again, compare
- `hs/test/Reach/Test_Reproduce.hs`
- `docs/src/guide/verified-solidity/verify.schema.json`
- `research/verum/assurance/reproducibility.md` - what was measured, and its limits

## Contract

**Risk**: R3. It changes files in `Verify/` and `Connector/`, which need human review. The intended change there only records. The worst consequence is a report or a `reproduced` that gives false confidence.

**Invariants**

1. What is proved and emitted stays the same: no golden, `.sol`, ABI or bytecode changes.
2. Nothing recorded is read back by the verifier. Recording cannot turn a failure into a success.
3. `undecided` is never `proved`, in the report or in the comparison.
4. The claims add up to the counts.
5. A digest is of the bytes that were used.
6. The command never uses the cache, never changes the program's folder and never uses the network.
7. `reproduced` is printed only after a complete second run.
8. Existing fields keep their names and meaning, and `vr_assumptions` keeps its content.

**Refusals**: the report is untrusted, because it may come from anyone. Each of these gives `not-compared` before the compiler starts: JSON that does not parse; no `vr_schemaVersion`, or an unknown major version; an absolute path, or one that leaves the root; a digest that is not one; an option outside the known set; `sol: false`. Options go to the new process as separate arguments, never through a shell. A package that is not installed is not fetched.

**Failure behaviour**: if the second run crashes or is stopped, the outcome is `not-compared`, and the temporary folder is removed. The original report is never written to. If a digest cannot be made while compiling, the compile fails and writes no `verify.json`.

**Simpler alternative rejected**: a script that hashes the files and compares counts, with no change to the compiler. It is smaller, but it can only list the files it guesses were read, cannot see the claims that were proved, and would call two different sets of 49 claims equal.

## Decisions

All five recommendations were approved on 2026-12-25.

| # | Question | Recommendation | Why |
|---|---|---|---|
| 1 | List every proved claim in `verify.json`, or in a file of its own? | **In `verify.json`**, grouped | One file is the marker that a compile is complete. If the largest report exceeds 1 MB, I will come back with numbers |
| 2 | With another version of a tool, refuse or continue? | **Refuse**, with exit 2 | A different tool gives a different result. Someone who wants that can verify normally |
| 3 | Where does the command live? | **`reachc --reproduce`**, and `reach-sol` passes it on | Releases have both. A `verum reproduce` can call it later (milestone 9) |
| 4 | Say in the report that ether payments are assumed not to exceed `UInt.max`? | **Yes, in a new field `vr_networkAssumptions`** with the shape of `vr_assumptions` | Today it is only in the guide. Adding it to `vr_assumptions` would break `verum-testnet.sh`, which refuses a report that has any |
| 5 | Record a digest of the `reachc`, Z3 and `solc` programs themselves? | **No** | They differ for each platform, so a report from a Mac could never be repeated on Linux. The price: a changed program that gives the right version is not noticed |

Assumptions that hold for every program, such as that Z3 and `solc` are correct, stay in the guide. The same paragraph in each report would tell its reader nothing.
What the contract checks at run time is already in `errors.json`, which `vr_outputs` identifies.

## Implementation Plan

### Phase 1: Foundation
The schema, its version, and the digests of files, options and tools.

### Phase 2: Core Implementation
The claims and the digest of the queries, then the command.

### Phase 3: Integration
CI, a report repeated on another platform, and the documents.

## Step by Step Tasks

### 1. Record a baseline
- Keep the reports and outputs of all playground programs, and the time of the post-quantum verifier, to compare with later.

### 2. Identify the inputs and options
- Hash each file where it is read, and collect companion files from the output of `solc`.
- Add `vr_schemaVersion`, `vr_inputs` and `vr_options`, with tests.

### 3. Identify the tools and outputs
- Return the settings that worked from `ETH_solc.hs`. Add `vr_solc` and `vr_outputs`.

### 4. Write the schema and its checker
- Check it against real reports: one that verified, one that failed, and one with a companion.

### 5. Record the claims
- Record where `verify1` and `verify1r` count, so that a claim cannot be counted and not listed.
- Add `vr_obligations`, and `vr_networkAssumptions` if decision 4 is approved.

### 6. Take the digest of the queries
- In `newSolverSet`, before the retries. Test that it stays the same with another limit, thread count and folder, and changes with a claim.

### 7. Add the command
- `Reproduce.hs`, the options, and `reach-sol`. Write the negative cases first.
- Stop the compiler from leaving a `.solc.json` file next to a companion contract. It does so today, which would break invariant 6, and fail in a folder that is read-only.
- A companion can be outside the program's folder, such as `../Vault.sol`. Decided on 2026-12-26: it is accepted if it is below the root, also after following links, and anything beyond is refused.

### 8. CI and documents
- Reproduce each playground program on a pull request.
- Before a release, reproduce the reports of macOS on Linux, and those of Linux on macOS. The approved text said to commit a few reports made on a Mac. Each change of the version, or of what the solver is asked, would have made those useless until somebody made new ones on a Mac, and `release.yml` builds for both platforms already.
- Update the guide, the tool page, the changelog and the capability matrix.

### 9. Run the Validation Commands

## Testing Strategy

### Unit Tests
The names of all fields; grouping and adding up of claims; the comparison, for each kind of difference; reading of paths and options.

### Integration Tests
Compile and reproduce: a program that verifies, one that fails, one with imports, one with a companion that imports another file, and one with several exports.

### Negative Cases

| Case | Must happen |
|---|---|
| One byte of the source, an import or a companion's import changes | 2, naming the file |
| A `z3` that answers `unknown` in the second run | 1: undecided, and not called false |
| A planted `unsat` in the cache made the first report say `verified` | 1: the claim is false |
| The report is edited to say `verified`, or a claim is removed from it | 1 |
| A `z3` or `solc` of another version | 2, before any proof |
| A path `../../secret` or `/etc/passwd`, or an option such as `; rm` | 2; the file is not read and nothing runs |
| A report from 0.1.14 | 2: too old |
| The second run is killed | 2, and no temporary folder is left |
| The program's folder is read-only | it works |
| A claim is stated differently, with the same message and line | the digest of the queries changes |

### Edge Cases
A program with no claims; a source outside the working directory (its Solidity is not compared, and the outcome says so); a file name with spaces or letters outside ASCII; a file that is not UTF-8; `solc` falling back to other settings; the same file imported twice.

## Acceptance Criteria

1. No golden changes, and the Solidity, ABI and error table of every playground program are the same bytes as in the baseline.
2. Every field in the [table](#1-new-fields) is in the schema, and every report made in the tests passes it.
3. For every playground program, the claims add up to the counts.
4. `--reproduce` gives 0 for every playground program, and for a program that fails to verify.
5. A report made on macOS is reproduced on Linux, with the same digest of the queries and the same bytecode. If it is not, the reason is found and documented before this is called done.
6. Every negative case has a test that runs in CI.
7. `verum-testnet.sh` and `check-verified-examples.sh` work without a change.
8. The post-quantum verifier takes at most 5% longer than in the baseline.
9. The guide explains the three terms at the top, and nothing calls a report a proof certificate.

## Validation Commands

- `cd hs && make hs-build`
- `scripts/check-goldens.py`
- `scripts/check-verum-playground.sh`
- `scripts/check-verum-regressions.py`
- `scripts/check-verum-differential.sh`
- `scripts/check-verified-examples.sh`
- `reachc --sol --no-smt-cache -o out examples/verum/merchant-treasury/index.verum && reachc --reproduce out/index.main.verify.json`
- `cd hs && make hs-format`, and `make sh-lint`

## Work Breakdown

**Complexity**: M - 9 steps and 4 new files. It touches three risk areas, but in `Verify/` and `Connector/` it only records. No migration and no external service.
**Recommended tickets**: 5
**Project**: Reproducible verification reports

| # | Title | Type | Scope | Domain | Priority | Depends On | AC |
|---|---|---|---|---|---|---|---|
| 1 | Identify inputs, options, tools and outputs in `verify.json` | feature | 1, 2, 3: the new fields, except the claims | backend | 2 | — | 1, 7 |
| 2 | Publish and test a schema for `verify.json` | feature | 4: the schema and its checker | backend | 3 | 1 | 2 |
| 3 | List every claim, and digest what the solver is asked | feature | 5, 6: the part in `Verify/`, for careful review | backend | 2 | 2 | 1, 3, 8 |
| 4 | Add `reachc --reproduce` | feature | 7: the command and its negative cases | backend | 2 | 3 | 4, 6 |
| 5 | Reproduce reports in CI and across platforms, and document it | chore | 8, 9 | ci-cd | 3 | 4 | 5, 9 |

## What this does not do

- It does not make the verifier right. The same mistake, made twice, is reproduced.
- It does not authenticate a report. Signing would be separate work, and says who made it, not that it is true.
- It does not cover Algorand, or a compile without `--sol`. The command refuses those reports.
- It does not record the version of the solver that `solc` uses to check companion contracts, because `solc` does not say.

## Notes

- No new library: `cryptonite` and `aeson` are used already.
- It needs a release before users have it. `VERSION` is not changed here.
- The measurements were made with a `z3` that also wrote down its input. They cover the raw input, with retries; the digest proposed here leaves those out.
