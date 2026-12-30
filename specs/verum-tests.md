# Feature: write contract tests in Verum

Status on 2026-12-29: **approved**, with the recommendations under [Decisions](#decisions). The main assumptions were tried by hand, and the results are under [What was tried](#what-was-tried). Tickets 1 (#243), 2 (#245) and 3 are implemented. Of ticket 4, the editor (#252), the error for a test file that is compiled (#254) and the guide are done.

## Feature Description
`reachc --test TipJar.test.verum` runs tests that are written in Verum, on the contract that `reachc --sol` emits.

Today a Verum program can only be tested in another language, which in this repository is Solidity with Foundry.
That is not needed for the contract, only for its tests.

A test file is ordinary Verum syntax, with a few functions for tests:

```verum
verum 0.1
import "../src/TipJar.verum" as TipJar

let owner = account("owner")
let visitor = account("visitor")

fn jarWith(amount: UInt) -> App {
  let jar = deploy(TipJar.main, owner, {})
  send(jar.Visitor.tip(amount), { from: visitor, pay: amount })
  jar
}

fn test_tips_add_up() {
  let jar = jarWith(1)
  let total = send(jar.Visitor.tip(2), { from: visitor, pay: 2 })
  expect(total == 3, "the total of two tips")
  expect(balance(jar) == 3, "what the jar holds")
}

fn test_nobody_else_withdraws(caller: { a: Address | a != owner }) {
  let jar = jarWith(5)
  refused(jar.Admin.withdraw(5), { from: caller }, "only Owner may call Admin.withdraw")
}
```

A test with parameters runs on many random values, and a refinement says which ones.

**The tests still run on Foundry.** The tool writes the Solidity, runs `forge`, and reports the results on the lines of the Verum file. The author needs `forge` installed, and does not need to read or write Solidity.

## User Story
As a developer who writes contracts in Verum
I want to write their tests in Verum too
So that I do not have to know Solidity, signatures and Foundry's cheat codes to check what the verifier does not prove

## Problem Statement
The verifier does not prove who should be paid, whether the right account was named, or whether money can leave. The guides tell authors to test those things.
To do so, an author now has to:

1. Know Solidity, and cheat codes such as `prank`, `deal` and `roll`.
2. Write signatures by hand: `Visitor_tip(uint256)`, `_reachp_3((uint256,uint256,bool))`. The step numbers are the compiler's choice, and so are the names of its structs.
3. Know that the constructor takes an extra first number, a time.
4. Copy the compiler's settings, or the tests run other bytecode than the report is about.
5. Accept weak tests of refusals. `vm.expectRevert()` passes for *any* refusal, so a test that a stranger cannot withdraw also passes if the amount was wrong.

The fifth is a matter of safety and not of convenience.
The compiler already writes the reason for each refusal to `errors.json`, and no test in the starter project uses it.

## Solution Statement
A new command, `reachc --test FILE.test.verum`, next to `reachc --reproduce`:

1. Parses the test file with the existing parser. **The grammar does not change.**
2. Verifies and compiles each imported program in a new process of this same compiler, as `--reproduce` does. If one does not verify, no test runs.
3. Checks the tests, and translates them to one Solidity file. Signatures come from `abi.json`, and reasons from `errors.json`.
4. Compiles the contract with the settings in its report, and checks the digest of the bytecode.
5. Runs `forge test --json` in a temporary folder, and prints each result with its line in the Verum file.

### The functions

| Function | Meaning |
|---|---|
| `account("name")` | An account. The same name is always the same account. It starts with no ether. |
| `deploy(P.main, who, { published }, { pay: n })` | `who` takes the first step. The record has the names that this step publishes. |
| `send(app.Api.f(args), { from: who, pay: n })` | Calls an `api`, which must accept, and gives its answer. |
| `app.View.f(args)` | Reads a view. |
| `refused(call, { from: who, pay: n }, "reason")` | The call must be refused, **for this reason**. |
| `publish(app.Bob, { guess: true }, { from: bob, pay: n })` | A step of a participant. |
| `timeout(app, { from: who })` | The step that is possible after a time limit. |
| `expect(c, "label")` | Fails the test if `c` is false. |
| `balance(x)` | The ether of an account or a contract. |
| `now()`, `wait(n)`, `waitSecs(n)` | The block number, and moving on by blocks or seconds. |

- `refused` also takes `deploy`, `publish` and `timeout`: `refused(publish(...), "reason")`.
- What a sender pays is given to them just before the call, and taken back if it is refused. So `balance(visitor)` is what the visitor *received*.
- `expect` and not `assert`, because in Verum `assert` means that the claim is proved. One name keeps one meaning.
- `send` and `pay`, because `call` and `paying` are words of the language and the parser refuses them as names.
- The reason is the `message` in `errors.json`. A check without a message is named by the text of its source line there.

### What tests can use at first

| Supported | Refused by name, with its line |
|---|---|
| `UInt`, `Bool`, `Address`, `Bytes(n)`, `Digest`, `()` and tuples of them | `Maybe`, `Either`, data types, arrays, records as values |
| `let`, `if`, arithmetic, comparisons, `and`, `or`, `not`, `digest(...)`, `UInt.max` | `match`, function values |
| Functions of the test file, with types for their parameters and result | functions of the program under test |
| ETH, blocks and seconds | tokens, other contracts, `Contract.new`, events, Algorand |

Functions of the program are refused on purpose. A test that computes the expected value with the code that it tests shows nothing.

Foundry tests in Solidity keep working, and stay the way to test the right-hand column.

## What was tried
On 2026-12-29, on an Apple silicon Mac, with `reachc` 0.1.17 (the build in `hs/`) and `forge` 1.10.1. `DEPS` pins 1.11.0.

| Question | Result |
|---|---|
| Does the parser read such a file today? | Yes, after two changes of names: it refused `call` and `paying`. `reachc` is unchanged. |
| Can a test tell why a call was refused? | Yes. Every refusal by a running contract that was tried carried `ReachError(n)`, and `n` is in `errors.json`. A call to a function that does not exist carried nothing. |
| Does a wrong reason fail? | Yes. A stranger who withdraws too much is refused by the rule on callers, and a test that expected "not that much in the jar" failed. |
| Can it run the bytecode of the report? | Yes, with `scripts/emitted_bytecode.py`, which compares the digest. |
| Is it fast? | `forge` took 0.06 seconds for three tests, two of them with 256 random values. Verifying the program takes most of the time. |
| Can a step be found by its line? | Yes in the coin toss: each of its five steps has its own line in the comments of the `.sol`. |

The Solidity for this was written by hand. The translator does not exist, and is most of the work.

## Relevant Files
- `hs/src/Reach/Reproduce.hs`, `hs/app/reachc/Main.hs`: the pattern for a second command with its own options and exit codes, which runs this compiler again.
- `hs/src/Reach/Verum/{Lexer,Parser,Syntax}.hs`: **read only**. All that the tool uses of the language.
- `hs/app/verum-interp/lib/VerumCalls.hs`: how values, signatures and commitments are encoded.
- `hs/test/Reach/Test_VerumInterp.hs`: a test that reads the imports of a module, to copy.
- `scripts/emitted_bytecode.py`: compiles with the report's settings and compares the digest. It needs Python, which a release does not have, so its rule is written again in Haskell.
- `scripts/verum-differential.py`: `numbered_steps` finds a step's function from its line.
- `examples/verum/foundry-test/replay/Replay.sol`: chooses a step by the state that the contract is in.
- `hs/test/Reach/Test_Compiler.hs`: compiles every `.verum` file in `examples/`, so it must leave out `.test.verum`.
- `scripts/check-verum-playground.sh`: the same, for `examples/verum`.
- `scripts/reach-sol`: passes `--reproduce` on, and must do so for `--test`.
- `examples/spending-limit-verum/`, `examples/verum/05-coin-toss/`: get the first tests.
- `vsce/server/`: compiles each `.verum` file that is open, and would show errors in every test file.
- `.github/workflows/ci.yml`, `AGENTS.md`, `docs/src/guide/`, `docs/src/tool/index.md`, `docs/src/changelog/index.md`.

### New Files
- `hs/src/Reach/VerumTest.hs`: options, running, and reporting.
- `hs/src/Reach/VerumTest/Translate.hs`: names, types, what is supported, and the translation. The plan had two modules, but giving an expression a type and writing it need the same facts.
- `hs/test/Reach/Test_VerumTest.hs`: unit tests.
- `hs/t/verum-test/`: a program and tests with every supported form.
- `scripts/check-verum-tests.py`: runs every `.test.verum`, with `--self-test`.
- `examples/spending-limit-verum/index.test.verum`, `examples/verum/05-coin-toss/index.test.verum`.
- `docs/src/guide/verum-tests/index.md`.

## Contract
**Risk**: R2 — a test that passes although the contract is wrong, so that somebody deploys it. It adds a public command and a public format. It does not change what `reachc` accepts, proves or emits, and changes no file in a High area of `AGENTS.md`. If a step turns out to need one, stop: that is R3, and needs a human review.

**Invariants**
- I1. A test passes only if it ran to its end on the bytecode whose digest is in the report.
- I2. The tool uses the lexer, the parser and the syntax tree, and nothing of `Lower`, `Eval` or what follows. Otherwise a mistake in the lowering would be on both sides. A unit test reads the imports.
- I3. What is not supported is refused with its line, before anything runs. It is never skipped or run in part.
- I4. `refused` passes only for the reason that is written. No reason, an unknown one, or a refusal without data is a failure.
- I5. No test counts as passed if it was not run. The number of tests in the file equals the number of results from `forge`.
- I6. Passing tests are never called a proof, in the output or in the guide.

**Refusals**, all before `forge` starts:
- a program that does not verify
- a file with no `test_` function, or a test without `expect`, `send`, `refused`, `publish` or `timeout`
- a reason that is not in `errors.json`, with the reasons that are
- a published record whose names are not those of a step
- a step that cannot be told from another one, with both lines
- an import that is not a `.verum` program
- `solc` in another version than the report names, or no `forge`

**Failure behaviour**: exit codes are 0 for passed, 1 for a failed test, and 2 for not run, as with `--reproduce`. If `forge` crashes, is stopped, or gives output that cannot be read, that is 2. The temporary folder is removed. Files next to the program are not changed.

**Text from a test file must not become code.** Labels and names are written to Solidity as bytes or as generated names, never pasted. `ffi` is off, the only folder that can be read is the temporary one, and `FOUNDRY_*` variables are not passed on.

**Simpler alternatives rejected**
- **Nothing, and better Foundry templates.** Helps with items 3 and 4 above, and the author still has to write Solidity.
- **A Solidity library for each contract, generated from its ABI.** Smaller, and gives names to steps and reasons. It is still Solidity. It is the fallback if the translator proves too large.
- **Run the tests in the reference interpreter.** No Foundry needed. But the emitted contract would not be tested, and the interpreter does not support every program.
- **`test` blocks in the grammar, or in the contract's file.** Changes the parser, a High area, and the digest of a program would change with its tests. Plain functions need neither.
- **A program of its own, instead of `reachc --test`.** A second binary to build, sign and install; `verum-interp` is 48 MB before stripping.

## Implementation Plan
### Phase 1: Foundation
The command, the checks and the translation for programs whose steps are all an `api`: `deploy`, `send`, `refused`, views, balances and time.

### Phase 2: Core Implementation
Random parameters with refinements, and good reports of failures. Then steps of participants and time limits, which need the step numbers.

### Phase 3: Integration
CI, the editor and the guide. The starter project changes only after a release has the command.

## Step by Step Tasks
IMPORTANT: Execute every step in order, top to bottom.

### 1. Write tests that must fail first
- `examples/spending-limit-verum/index.test.verum`: the tests of `SpendingLimit.t.sol`, except the random sequences and the gas benchmark.
- Four faults to plant in copies of that program, each of which still verifies. Check each with `reachc --sol` first, and replace any that is refused:
  - the owner may spend too
  - the wrong account is paid
  - the period is one block too short
  - `spend` answers with the wrong number
- Leave `.test.verum` out of the golden tests, and check that the count of the other tests did not change.

### 2. Check a test file
- Resolve names, give every expression a type, and refuse what the table above refuses.
- Read `abi.json` for the arguments and answer of each `api` function and view.
- Unit tests for each refusal.

### 3. Translate to Solidity
- One Solidity function for each test, and one for each helper.
- Arithmetic is checked. An overflow in the test fails it, and says that it was in the test.
- Unit tests of the generated Solidity, and a program with every supported form.

### 4. Run and report
- `--test` in `hs/app/reachc/Main.hs`, and in `scripts/reach-sol`.
- Compile the program again, compile its bytecode with the report's settings, compare the digest, run `forge`, and match the results.
- A call that is refused without `refused` prints the reason and its line in the *program*.
- Run the tests of step 1 on the correct program, and on each fault.

### 5. Random parameters
- A refinement on a parameter becomes `vm.assume`. One inside a tuple is refused, because it would be ignored. If too few values fit, `forge` fails the test, and the tool says why.
- A random `Address` is never the contract, the test itself, a precompile or one of Foundry's own addresses. The guide says so.
- The seed is fixed and printed. `--seed` and `--runs` change it.
- A failure prints the values, by the names of the parameters.

### 6. Steps of participants
- Find the function of a step from its line, as `numbered_steps` does. When several fit, use the one that belongs to the contract's state, as `Replay.sol` does.
- If two still fit, refuse and name both lines. A `closeTo` on the line of its step can be told apart, because its check of the state has no line in `errors.json`; another step of a participant there cannot, so then say to put `within` on its own line.
- A case of a `fork` or a `reduce` that is of a participant is refused: its function also takes the choice of the case.
- `examples/verum/05-coin-toss/index.test.verum`: both winners, a wrong opening, and silence of each player.

### 7. Check the check
- `scripts/check-verum-tests.py` runs every `.test.verum` in the repository.
- `--self-test` plants the faults of step 1, a wrong reason, a changed bytecode, a `forge` that reports one test too few, and one that crashes. Each must be noticed.
- Add both to `ci.yml`, in the job `verum-playground`.

### 8. Editor and guide
- The VS Code extension highlights test files, and does not compile them as programs.
- `reachc --sol` on a `.test.verum` file says to use `--test`.
- The guide: a first test, each function, what is refused, when to use Solidity instead, and that tests are not proofs. CI runs its examples.
- `docs/src/tool/index.md`, `AGENTS.md` and the changelog.

### 9. Run the validation commands
- All of those below.

## Testing Strategy
### Unit Tests
- Types and names: each supported form, and each refusal with its line.
- Generated Solidity for each function in the table.
- Reasons: one that occurs at several numbers, one that is unknown, and a check without a message.
- Imports of the new modules (I2).

### Integration Tests
- The two example files pass on the emitted bytecode.
- Their results agree with the Solidity tests for the same rules.

### Negative Cases

| Invariant or refusal | Try | Must happen |
|---|---|---|
| I1 | Change one byte of the bytecode, or the settings in the report | exit 2 |
| I2 | Import `Reach.Verum.Lower` in a new module | the unit test fails |
| I3 | A test that uses a token, or `match` | exit 2, with the line |
| I4 | A stranger withdraws too much, and the test expects the reason about the amount | the test fails, and prints the real reason |
| I4 | A call to a function that the contract does not have | refused before `forge` |
| I5 | A stand-in `forge` that leaves out one result | exit 2 |
| Wrong contract | Each of the four faults | exit 1, on the test that covers it |
| No rule at all | Remove the rule on who may spend, so that the contract no longer has that reason | exit 2, with the reasons that there are |
| Not verified | A program with a false `assert` | exit 2, with its diagnostics |
| No tests | A file with only helpers | exit 2 |
| Text as code | A label with a quote, a line break and Solidity in it | it is printed as text |
| Foundry settings | `FOUNDRY_FFI=true` in the environment | `ffi` stays off |

### Edge Cases
- `api` functions that take or give `()`, and a program without an `api`.
- Two contracts in one test, of the same program and of different ones.
- An account that receives ether from its own call.
- `wait(0)`, and `UInt.max` as an amount and as a deadline.
- A path with spaces.
- A contract that ends, and is then called.

## Acceptance Criteria
1. `reachc --test examples/spending-limit-verum/index.test.verum` passes on the correct program, and exits with 1 on each of the four faults, all of which verify.
2. A call that is refused for another reason than the one written fails the test, and the output has both reasons.
3. Every row of the negative cases has a test that fails if the rule is removed.
4. A test with a parameter runs on 256 values by default, the same ones on each run, and a failure prints the values.
5. The tests of the coin toss contain no step number, and cover both winners and both time limits.
6. The two example test files contain no Solidity, signature or address.
7. `reachc` gives the same `.sol`, `abi.json` and `errors.json` for every program as before, and no existing golden changes.
8. CI runs every `.test.verum` file and the self-test.
9. An installed release runs the examples of the guide with `forge` as the only other tool.
10. The guide says what is not supported, and that passing tests are not a proof.

## Validation Commands
```bash
cd hs && make expand && make hs-build
scripts/check-goldens.py
scripts/check-verum-tests.py --self-test
scripts/check-verum-tests.py
scripts/check-verum-playground.sh
examples/spending-limit-verum/foundry-test/run.sh   # after `reachc --sol` there
scripts/check-verum-editor-parser.sh
cd hs && make hs-format
make sh-lint
git diff --stat origin/main -- hs/src/Reach/Verum hs/src/Reach/Verify hs/src/Reach/Connector hs/smt2 hs/sol hs/grammar   # must be empty
```

## Work Breakdown

**Complexity**: M — 9 steps, 8 new files, two subsystems (the compiler's command line, and the editor and docs), no migration. Foundry is already used here.
**Recommended tickets**: 4
**Project**: Verum tests

| # | Title | Type | Scope | Domain | Priority | Depends On | AC |
|---|---|---|---|---|---|---|---|
| 1 | Run tests written in Verum on contracts with an `api` | feature | Steps 1 to 4, and the part of 7 that covers them: `--test` with `deploy`, `send`, `refused`, views, balances and time, in CI | backend | 2 | — | 1, 2, 3, 6, 7, 8 |
| 2 | Run a Verum test on random values | feature | Step 5: parameters, refinements, seeds, and printed values | backend | 2 | 1 | 3, 4 |
| 3 | Test the steps and time limits of participants in Verum | feature | Step 6: `publish` and `timeout`, and the tests of the coin toss | backend | 3 | 1 | 3, 5, 6 |
| 4 | Document Verum tests and support them in the editor | feature | Step 8: guide, tool page, changelog, extension | docs | 3 | 2, 3 | 9, 10 |

Step 9 is part of each ticket.

## Decisions
All four were approved on 2026-12-29.

1. **Is it fine that Foundry stays underneath?** Yes. It is a well-tested EVM that the project already uses, and the author sees only Verum.
2. **Must `refused` always have a reason?** Yes. It makes a test a little longer, and stops it from passing for the wrong reason.
3. **Should the existing Solidity tests be translated?** No, apart from the two examples. Many use tokens, hostile contracts or cheat codes that this does not support, and they are a second opinion on the tool itself.
4. **Is `.test.verum` the right name?** Yes: editors that know `.verum` highlight it already.

## Notes
- **The starter project** ([#238](https://github.com/KBryan/verified-solidity/pull/238)) would gain the most, but it uses a released compiler. Change its tests after a release that has `--test`. This does not have to delay that PR.
- **`verum-differential` stays.** It checks the compiler on random calls, and these tests check what one author meant.
- **Later, if somebody needs it:** tokens, random sequences of calls, events, and tests on Algorand.
- **Also possible later:** remove each guard of a program in turn, and say which ones no test notices. `scripts/check-verum-guards.py` does this for the playground.
- No new library is needed: `cryptonite` (Keccak and SHA-256), `aeson`, `process` and `temporary` are used by the compiler already.
