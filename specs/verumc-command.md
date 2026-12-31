# Feature: one command, `verumc`

Status on 2026-12-31: steps 1 to 5 are **implemented**, and nothing is released. Step 7 waits for a release.
The choices are under [Decisions](#decisions).

## Feature Description

One command, `verumc`, compiles, proves and tests a Verum program.
It replaces `reachc`, the compiler, and `reach-sol`, a script that runs `reachc --sol`.
Both old names go away: on 2026-12-31 the maintainer said that nobody else uses the language, so nothing is kept for compatibility.

## User Story

As someone who writes contracts in Verum
I want to run a compiler that is named after the language
So that I do not have to learn what Reach is before my first contract

## Problem Statement

The language is Verum, its files end with `.verum`, and its guide is called Learn Verum, but the compiler is `reachc`, and most of the guides run it through a second command, `reach-sol`.
Learn Verum needs a paragraph to explain why.
The name is also in every error message, every report and the name of every release.

## Solution Statement

Rename the executable in the Haskell package from `reachc` to `verumc`, and everything in this repository that runs it.
The installer writes `verumc` only.

`reach-sol FILE` becomes `verumc --sol FILE`, with the same options.
The script does four things that a plain `reachc --sol` might not:

- It stops if `z3` or `solc` is missing, and warns if one has another version. The compiler does both already, in `hs/src/Reach/Tools.hs`.
- It lists the files that it wrote. This moves into the compiler.
- It passes `--disable-reporting`. The compiler sends nothing anywhere in any case; the option stays accepted.
- It passes `--reproduce` and `--test` on. They are options of the compiler.


What the name is part of:

| Where | Files | What happens |
|---|---|---|
| Expected test output in `hs/t` and `examples` | 522 | Made again by the test suite. Each has one line that begins with `reachc: `, which comes from the name of the executable |
| Compiler, its build and Dockerfiles in `hs/` | 21 | Changed by hand |
| Haskell tests that run the compiler | 13 | Changed by hand |
| `scripts/`, `action/`, `.github/` | 37 | Changed by hand |
| Guides, videos and the changelog | 18 | Changed by hand, except old changelog entries |
| Old specs and recorded evidence in `research/` | 68 | History stays as it is. Instructions that people still follow change |

The counts are of 2026-12-31, from `git grep -l reachc`.
`reach-sol` is in 34 files outside history, many of them the same.

## Relevant Files

Use these files to implement the feature:

- `hs/package.open.yaml`: declares the executable. `hs/package.yaml` is made from it.
- `hs/app/reachc/Main.hs`: what `--version` prints, and one error message. The folder moves to `hs/app/verumc/`.
- `hs/src/Reach/BuildInfo.hs`: `compilerJson`, the name in `verify.json`, in the diagnostics and in `reproduction.json`.
- `hs/src/Reach/Connector/ETH_Solidity.hs`: `writeRevertTable` has the name in `errors.json`. **High risk path**; only this string changes.
- `hs/src/Reach/{CommandLine,Compiler,Parser,Reproduce,Tools,VerumTest}.hs` and `hs/src/Reach/Connector/ETH_SolCheck.hs`: the name in messages.
- `hs/app/reach/Main.hs`: the `reach` command, which runs the compiler in three ways.
- `hs/Makefile`: `hs-build`, `reachc-dist`, `watch-reachc`.
- `hs/Dockerfile.reachc`, `hs/Dockerfile.m1`: copy the executable into images.
- `hs/test/Reach/Test_*.hs`: run the compiler by name.
- `scripts/release/{package,make-installer,install,check-installer}.sh`: the archive and the installer.
- `scripts/reach-sol`: the script that goes away. `starter/check.sh`, `action/verify.py`, `scripts/verum-testnet.sh`, `scripts/check-verum-testnet.sh` and `scripts/check-verum-videos.sh` run it.
- `hs/src/Reach/Compiler.hs`: also gets the list of files after `--sol`.
- `scripts/check-goldens.py` and the other scripts that `git grep -l reachc scripts examples` lists: find the compiler on `PATH`, or with `stack exec -- which`.
- `scripts/verum-hunt.py`: also reads the version that the compiler prints, but only the number, so it accepts either name already.
- `.github/workflows/{ci,release}.yml`, `.github/actions/compiler/action.yml`: build, pack and run it.
- `action/install.sh`: installs a release, and compares what `--version` prints.
- `docs/src/guide/verified-solidity/verify.schema.json`: says that the name is always `reachc` today.
- `docs/Learn-Verum.html`, `docs/src/`, `videos/`, `agent-skills/verum/`, `starter/`, `vsce/`, `README.md`, `SECURITY.md`, `AGENTS.md`, `manifest.yml`, both `hie.yaml`: tell people what to type, or where the code is.

### New Files

None.
`hs/app/reachc/Main.hs` moves.

## Contract

**Risk**: R3, because `hs/src/Reach/Connector/` needs a human review and the installer changes. Only names and one printed list change, so the likely mistakes are small: a caller that was missed, or a check that runs an old compiler.

**Invariants**:

1. For every program, the emitted `.sol`, `.abi.json`, bytecode, TEAL and set of proved claims are the same as before.
2. A check in this repository never runs an old `reachc` that an earlier build left on disk.
3. `reach compile` still works with the published Docker images, which have only `reachc`.

**Refusals**:

1. The installer refuses to replace a `verumc` that no installer of this project made, before it downloads anything.
2. `verumc --sol` lists no files if it refuses a program.
3. The action refuses a release whose `--version` names another version.

**Failure behaviour**: As now, a failed download, a wrong checksum or a solver that does not run leaves the earlier install as it was.

**Simpler alternative rejected**: Install `verumc` as a second name and change nothing else. Errors would still begin with `reachc:`, because GHC's runtime prints the name of the file that it started. I tried `withProgName`: it changes what the program sees, and not that prefix. Reports, archives and `--version` would also still say `reachc`.

## Decisions

1. **`reachc` does not keep working.** Decided by the maintainer's answer on 2026-12-31. Someone with 0.1.21 deletes `~/.local/bin/reachc`, `~/.local/bin/reach-sol` and `~/.local/share/reachc`, which the changelog says.
2. **The name in reports changes**: `vr_compiler.name` and the same field in `errors.json`, diagnostics and `reproduction.json`. `vr_schemaVersion` stays `1.0`, because the field still means the same.
3. **`--version` prints** `verumc 0.1.x (COMMIT) - Verum compiler`.
4. **The environment variables stay**, such as `REACHC` and `REACHC_BUILD_COMMIT`. Nobody has to type them.
5. **`reach-sol` is folded into `verumc`**, also decided on 2026-12-31. The mode is still chosen with `--sol`: without it, `verumc index.verum` writes the JavaScript backend, as now.
6. **`reach sol` and the rest of the `reach` command stay.** They belong to the older Reach tools.
7. **When**: after the branches that add expected outputs are merged, because this changes 522 of those files.

## Implementation Plan

### Phase 1: Foundation

Rename the executable, and let it list what `--sol` wrote.

### Phase 2: Core Implementation

Change its callers, make the expected outputs again, and change the archive and the installer.
Phases 1 and 2 are one pull request: the tests and the release scripts fail if only a part is there.

### Phase 3: Integration

Release it.
Then change the guides, the action and the starter project together, and delete `scripts/reach-sol`.
They install a published release, so they cannot say `verumc` before there is one.
Between the release and that merge, the quick start does not work, so have the pull request ready.

## Step by Step Tasks

IMPORTANT: Execute every step in order, top to bottom.

### 1. Rename the executable

- `git mv hs/app/reachc hs/app/verumc`, and change `hs/package.open.yaml` and both `hie.yaml`. Run `make expand`.
- Change the name in the Haskell sources listed above, including `compilerJson` and `writeRevertTable`.
- Have `writeRevertTable` take the name from `Reach.BuildInfo`, so that it is in one place. Its fields stay `name` and `version`.
- `hs/Makefile`: build `reach:exe:verumc`, and rename `reachc-dist` and `watch-reachc`.
- Stack keeps the old `bin/reachc` in the local install root; I saw it do so. `hs-build` does not delete it: that needs a deletion with a computed path, which the maintainer has not approved. Instead, nothing here may run `reachc`. To check that, put a `reachc` there that fails, and run every check.

- `Compiler.hs`: after `--sol` succeeds, print each file that it wrote, once, in a fixed order. Take the names from what was written and not from a search of the folder, where files of an earlier program can be.

### 2. Change what runs it

- `hs/app/reach/Main.hs`: the two local ways run `verumc`. The `docker exec` line **stays `reachc`**, because the published images are of 0.1.13.
- `hs/Dockerfile.reachc` and `hs/Dockerfile.m1`: copy `verumc`, and add a link named `reachc` for that line.
- `scripts/reach-sol`: run `verumc`, and do not list the files a second time. It stays in the repository until step 7, because `starter/check.sh` needs it with the published release and with this build.
- `scripts/verum-testnet.sh`, `scripts/check-verum-testnet.sh` and `scripts/check-verum-videos.sh`: run `verumc --sol`. Record `videos/programs/*.txt` again.
- Leave `released()` in `scripts/check-verum-false-claims.py` and the `REACHC_0_1_14_*` and `REACHC_0_1_15_*` pins in `DEPS`: they name old archives.
- Every script in `scripts/` and `examples/` that finds the compiler, including the two `run.sh` that look for `hs/.stack-work/install/*/*/*/bin/reachc`.
- Stand-ins for the compiler in self-tests, such as those in `scripts/check-verum-hunt.sh`.
- `ci.yml` and `.github/actions/compiler/action.yml`.
- `hs/test/Reach/Test_*.hs`.

### 3. Make the expected outputs again

- Run `scripts/check-goldens.py --propose DIR`, and apply `changed.patch`. Do not edit the files by hand.
- Check that the patch only replaces `reachc: ` with `verumc: ` at the start of a line, with the command under [Validation Commands](#validation-commands). The other expected change is the list of files, in tests of `--sol`. Look at anything else one by one.

### 4. Change the archive and the installer

- `package.sh`, `make-installer.sh` and `release.yml`: the archive is `verumc-VERSION-PLATFORM.tar.gz`, with `bin/verumc` and without `reach-sol`. The title and the notes of the release say `verumc`.
- `install.sh`: install in `share/verumc/VERSION`, and write `verumc`. Its last line says `verumc --sol index.verum`.
- `hs/Makefile`: the distribution has no `reach-sol` either.
- `check-installer.sh`: use the new names, and check the refusal under [Negative Cases](#negative-cases).

### 5. Write the changelog entry

- Say that `reachc` is now `verumc`, that `reach-sol FILE` is now `verumc --sol FILE`, and which three old paths to delete.
- `verify.schema.json`: the name is `verumc`, or `reachc` in reports of earlier versions.

### 6. Validate, review and release

- Run the `Validation Commands`.
- Ask for a human review of `ETH_Solidity.hs`, `ETH_SolCheck.hs`, `install.sh` and `release.yml`.
- After the merge, run the Release workflow by hand on `main`, which makes a rehearsal, before pushing a tag.

### 7. Change the docs and the pins, after the release

- Learn Verum, `docs/src/`, `videos/`, `agent-skills/verum/`, `starter/`, `vsce/`, `README.md` and `SECURITY.md`. `AGENTS.md` and `manifest.yml` changed with the code, as they name its paths.
- Learn Verum explains why the compiler is called `reachc`. Delete that.
- The uninstall instructions name the new folder.
- `starter/check.sh` and `action/verify.py` run `verumc --sol`. Then delete `scripts/reach-sol`, and its entries in `AGENTS.md` and `manifest.yml`.
- `action/install.sh` runs `verumc`. Replace 0.1.21 in `action/releases.txt` with the new release, and pin that in the starter project.
- The comments in `examples/spending-limit-verum/index.test.verum` and `examples/verum/05-coin-toss/index.test.verum`, with their `md5` in `docs/src/guide/verum-tests/index.md`.
- Run `scripts/make-agent-docs.py`.
- Leave old changelog entries, specs and evidence as they are.
- Run the `Validation Commands` again.

## Testing Strategy

### Unit Tests

- `Test_VerifyReport.hs` and `Test_Diagnostics.hs` expect `verumc` as the name.
- A test of `errors.json` expects the same name as in `verify.json`.
- A test of `--sol` expects the list of files after a success, and none after a refusal.
- The self-test of `verum-hunt.py` has a `verumc` version beside those of `reachc`.

### Integration Tests

- The whole golden suite, for ETH and ALGO.
- `check-installer.sh` on Linux and macOS, from the Release workflow, which runs on this pull request because it changes `scripts/release/`.
- `.github/workflows/action.yml` with the new release.

### Negative Cases

| For | Try | Expect |
|---|---|---|
| Invariant 1 | Compile `examples/verum/` and `examples/verified-*/` with 0.1.21 and with the new build | The `.sol` and `.abi.json` files are identical |
| Invariant 2 | Put a `reachc` that exits with 97 in the local install root, and run the checks | They pass, and none of them started it |
| Invariant 3 | `reach compile` with the published image | It compiles as before |
| Refusal 1 | Put a file of one's own at `bin/verumc`, and install | It fails, the file is unchanged, and nothing was downloaded |
| Refusal 2 | Compile `examples/verum/01-hello/rejected-type.verum` with `--sol`, in a folder that has files of an earlier success | It exits with 1 and lists nothing |
| Refusal 3 | Let `--version` print another version, in the action | It fails with "this is not" |

### Edge Cases

- A report made by `reachc` of an earlier version, given to `verumc --reproduce`: it says `not-compared` because of the version, as between any two versions now.
- A report from a build before the rename with the same version and commit unknown: the name is not compared, so it is still reproduced.
- An install folder with a space in its name.

## Acceptance Criteria

1. `verumc --version` prints a line that begins with `verumc `, and an error message begins with `verumc: error[`.
2. The installer writes one command, `verumc`, and `verumc --sol FILE` lists the files that it wrote.
3. The new `verify.json`, `errors.json`, diagnostics and `reproduction.json` name `verumc`, and the schema accepts them.
4. The emitted Solidity and ABI of the examples are byte for byte those of the commit before the rename.
5. Each change in the expected outputs is the prefix `reachc: ` becoming `verumc: `, the list of files after `--sol`, or is explained in the pull request.
6. The action installs and verifies with the new release.
7. Outside history, and the places that this plan names as staying, `git grep -wE 'reachc|reach-sol'` finds nothing, and `scripts/reach-sol` is gone.
8. The refusals under [Negative Cases](#negative-cases) hold in CI.
9. Every command in the README, Learn Verum and the starter project works with the latest release once ticket 2 is merged.

## Validation Commands

Execute every command to validate the feature works correctly with zero regressions.

- `cd hs && make expand && make hs-build`
- `scripts/check-goldens.py` (needs Docker)
- `git diff -U0 main -- 'hs/t/*.txt' 'examples/*.txt' | grep '^-[^-]' | sed 's/^-reachc: /verumc: /' | sort > old; git diff -U0 main -- 'hs/t/*.txt' 'examples/*.txt' | grep '^+[^+]' | sed 's/^+//' | sort > new; diff old new` prints only the lists of files after `--sol`. Write both files outside the checkout.
- `scripts/check-verified-examples.sh`
- `scripts/check-verum-playground.sh`
- `scripts/check-verum-tests.py`
- `scripts/check-reach-run.sh`
- `scripts/check-verum-hunt.sh`
- `scripts/check-verum-false-claims.py --self-test`, which also runs two old releases
- `scripts/check-mainnet-readiness.py --self-test`
- `action/verify.py --self-test`
- `scripts/check-starter.sh`
- `scripts/check-learn-verum.py`
- `make sh-lint`
- `git grep -nwE 'reachc|reach-sol' -- . ':!hs/t' ':!specs' ':!research' ':!docs/src/changelog'`, and read what is left

## Work Breakdown

**Complexity**: M — 7 steps, no new files, no migration or outside integration, and two subsystems: the compiler with its callers, and the release with its installer. A third, `Connector/`, changes only in a string, so this does not need to be split into several specs.
**Recommended tickets**: 2, one below the usual range for M, because the rename cannot be split
**Project**: One command, verumc

| # | Title | Type | Scope | Domain | Priority | Depends On | AC |
|---|---|---|---|---|---|---|---|
| 1 | Rename `reachc` to `verumc`, and let it do what `reach-sol` does | feature | Steps 1 to 6: executable, callers, expected outputs, installer, changelog and release | backend | 2 | — | 1, 2, 3, 4, 5, 8 |
| 2 | Tell users to run `verumc`, and remove `reach-sol` | chore | Step 7: guides, starter, action and pins, merged once the release is published | docs | 2 | 1 | 6, 7, 9 |

## Notes

- No new library is needed.
- Most of the size is in the expected outputs, which are made by a script and checked by a command. About 70 files of code, tests, scripts and workflows need care.
- Files named after `reachc`, such as `hs/Dockerfile.reachc`, `specs/reach-sol-rust-crate.md` and `specs/prebuilt-reachc.md`, keep their names. Users do not see them, and other files link to them.
- Internal names such as the package `reach`, the modules `Reach.*` and the contract `ReachContract` do not change. `ReachContract` is in the emitted Solidity, so changing it would change every contract.
