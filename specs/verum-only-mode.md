# Feature: Verum-only mode

Status on 2026-12-26: **implemented**, with the recommendations under [Decisions](#decisions-needed), which were approved.
Making it [the default](#later-making-it-the-default) is not.

## Feature Description
`reachc --verum-only` refuses a program unless every source file it is made of is a `.verum` file.
That covers the program, everything it imports, everything those files import, and files from packages.
Without the option nothing changes.

## User Story
As the author or reviewer of a Verum contract
I want the compiler to refuse code that Verum's rules do not cover
So that I can rely on those rules for the whole program, and not only for the files I opened

## Problem Statement
Verum refuses some forms of Reach, but a `.verum` file can import a `.rsh` or `.rmo` file, where none of the refusals apply.
The guides say so, and `docs/src/guide/verum-agents/index.md` tells agents not to use an import to get around a refusal.
Nothing enforces that.

I ran two cases with the compiler built from this checkout, using `--sol`:

| Case | Written in Verum | Through a `.rsh` import |
|---|---|---|
| `assume(x < 9)` in an `at` block | refused, `RP0014` | verifies, also if a second `.verum` file is between the two |
| a function that takes a step and pays out `balance()` | refused by the rule "steps inside a branch or a function" (from the guide, not run) | verifies; the protocol shows only `finish()` |

### How serious it is
This is a gap in what a reader can rely on, and **not a known fault in the proofs**.
- Imported code goes through the same verifier.
- In the first case, Verum's own `check(x < 9)` proves the same claim.
- In the second, the emitted contract still checks who the sender is.
- `verify.json` already lists the imported file in `vr_inputs`, but nobody is told to look.

## Solution Statement
Add one check where the compiler resolves the path of a source file (`gatherDeps_file`).
With the option, a path that does not end in `.verum` is an error, `RP0015`, before the file is read.
All imports pass through that function, so indirect imports and packages need no code of their own.

```
reachc: error[RP0015]: `--verum-only` refuses the import `helper.rsh`, because Verum's rules do not apply in it. Write it in Verum, or compile without `--verum-only`

  ./lib.verum:2:14:import from
```

The error is at the `import` that names the file, which can be in an imported file.
If the program itself is not a `.verum` file, the message says that instead.

### What it does not cover
- **The standard library**, which is written in `.rsh` and is part of the compiler. It is trusted, as now.
- **Companion Solidity** (`ContractCode`). It is not an import, has its own check, and is listed in `vr_inputs` as `companion`.
- **Other contracts** that the program calls. `vr_assumptions` lists what the proof relies on.
- **What the program means.** A program can pass and still let the wrong account withdraw.

### Nothing new in the report
`verify.json` does not record the option.
The fact can be read from any report, whether or not the option was used: every entry of `vr_inputs` with the role `source`, `import` or `package` has a path that ends in `.verum`.
A new key in `vr_options` would do harm: `--reproduce` refuses a report whose options are not exactly those it knows.

## Relevant Files
- `hs/src/Reach/Parser.hs`: `Env`, `ParserError`, `gatherDeps_file`, `gatherDeps_top`.
- `hs/src/Reach/Verum.hs`: `isVerumPath`, the test that already decides how a file is parsed.
- `hs/src/Reach/Compiler.hs`: `CompilerConfig`, and both calls of `gatherDeps_top`. The one for the standard library passes `False`.
- `hs/src/Reach/CommandLine.hs`, `hs/app/reachc/Main.hs`: the option. `reach compile` and `reach sol` use the same parser and pass their arguments on.
- `hs/src/Reach/Diagnostics.hs`: `RP0015` gets the existing category `import`.
- `scripts/reach-sol`: accepts the option and passes it on.
- `hs/test/Reach/Test_Compiler.hs`: options by fixture name, as for `algo_strict*`.
- `hs/test/Reach/Test_VerifyReport.hs`, `Test_Diagnostics.hs`, `Test_Inputs.hs`.
- Docs: `rsh/errors`, `tool`, `guide/verum`, `guide/verum-agents`, `guide/verum-guarantees`, `guide/compiler-diagnostics`, `changelog`.

## Contract
**Risk**: R1. The option can only refuse programs. The danger is a hole in it, which would be a false promise.
**Invariants**:
- I1. If a compile with the option succeeds, every `source`, `import` and `package` in `vr_inputs` ends in `.verum`.
- I2. Without the option, every program has the same output and exit status as before.
- I3. With the option, a program made only of `.verum` files has the same output as without it.

**Refusals**: a `.rsh`, a `.rmo`, or any other extension. This includes `.VERUM`, since `isVerumPath` is case-sensitive and such a file would be parsed as Reach.
**Failure behaviour**: exit 1 with `RP0015`, before verification.
**Simpler alternatives rejected**:
- A script that reads `vr_inputs` afterwards. It works today, but the contract has been emitted by then, and the error has no line.
- A refusal in the Verum frontend (`Reach/Verum/Lower.hs`). It sees one file at a time, and not the default file name of a package.

## Step by Step Tasks

### 1. The check
- Add `e_verumOnly` to the parser's `Env`, and a parameter to `gatherDeps_top`.
- Add `Err_Parse_NotVerum` at the end of `ParserError`, with index 15.
- In `gatherDeps_file`, test `src_abs` after the path is resolved and before `updatePartialAvoidCycles`.

### 2. The option
- Add `--verum-only` to `reachc` and to `scripts/reach-sol`, with its usage text.
- Map `RP0015` to `("parse", "import")` in the diagnostics.

### 3. Tests
- Compile fixtures named `verum_only*`, and `Err_Parse_NotVerum`, with the option.
- Add the cases under [Testing Strategy](#testing-strategy).

### 4. Docs
- Add `RP0015` to the error reference (`Test_Docs` fails without it, and `Test_Eval` without a fixture named after the constructor), and the option to the tool reference.
- Name the option in the Verum guide beside "escape hatch", and in the guarantees beside "Imported `.rsh` modules".
- Tell agents to compile with it, in place of the rule that nothing enforces.
- Add a changelog entry.

### 5. Run the Validation Commands

## Testing Strategy

| Case | Expected |
|---|---|
| A `.verum` program with no imports | compiles |
| `.verum` imports `.verum` | compiles |
| `.verum` imports `.rsh` by name, and as a whole module | `RP0015` at the import |
| `.verum` imports `.rmo` | `RP0015` |
| `.verum` imports `.verum`, which imports `.rsh` | `RP0015`, in the second file |
| The program is a `.rsh`, also one that imports only `.verum` | `RP0015` |
| An installed package whose file is `.rsh`, or that names no file (`index.rsh`) | `RP0015` |
| An installed package whose file is `.verum` | compiles |
| The import names a `.rsh` that does not exist | `RP0015`, since the file is not read |
| A `.verum` file with Reach in it | `RP0014`, as now |
| `--diagnostics` | `code` is `RP0015`, `category` is `import` |
| `--reproduce` on a report made with the option | reproduced |

To show that the tests can fail, move the check so that it covers only the program's own imports.
The indirect case must then fail.

## Acceptance Criteria
1. Each row of the table is a test and passes.
2. No existing golden output changes (I2).
3. Every accepted program in `examples/verum` compiles with the option, to the same Solidity (I3).
4. `verify.json` and its schema do not change.
5. `reachc`, `reach sol` and `scripts/reach-sol` all accept the option.
6. The docs say what the option does not cover.

## Validation Commands
```bash
cd hs && make expand && make hs-build
cd hs && HS_TEST_ARGS='-p erum' make hs-test
scripts/check-goldens.py
scripts/check-verum-playground.sh
cd hs && make hs-format
make sh-lint
```

## Work Breakdown
**Complexity**: S — 5 steps, no new module, no migration.
**Recommended tickets**: 1

| # | Title | Type | Scope | Domain | Priority | Depends On | AC |
|---|---|---|---|---|---|---|---|
| 1 | Add `--verum-only` | feature | Steps 1 to 5 | backend | 2 | — | 1 to 6 |

## Later: making it the default
This is not part of the ticket.
A `.verum` program would be refused if it imports anything else, unless `--allow-rsh-imports` is given. A `.rsh` program would compile as before.

In this repository only three `.verum` files import a `.rsh` directly, and all three are tests (`verum_lib`, `verum_probe_forms`, `verum_probe_imported_interface`).
I do not know how many programs elsewhere do.

Before the change:
1. Port `examples/pq-authority-account` to Verum, or write down what Verum lacks for it. It is the largest test of whether people still need the fallback.
2. Release at least one version that warns about such imports.
3. Make `--reproduce` pass `--allow-rsh-imports`, or it would refuse reports of programs with such imports. The hashes in the report already fix which files are used.

## Decisions needed
1. **Start as an option, and not as the default?** I recommend yes. The guide offers `.rsh` imports as the way to write what Verum lacks, so refusing them at once would break programs that followed it.
2. **Refuse `.rmo` too?** I recommend yes. Verum's rules do not apply there either.
3. **The name `--verum-only`?** I recommend it over `--strict`, which does not say what is strict, and is close to `--algo-strict`.
