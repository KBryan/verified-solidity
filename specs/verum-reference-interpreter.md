# Feature: test the compiler against a reference interpreter

Status on 2026-12-25: **approved**, with the recommendations under [Decisions](#decisions-needed), and the prototype is implemented. See [Results](#results).
This is item 7 of the plan to close the gaps in Verum: this spec, and a small prototype.

## Feature Description

A small interpreter that runs a Verum program directly from its syntax tree, without lowering it to Reach.
A script makes random calls on the interpreter and on the emitted Solidity, and compares what happens.

## User Story

As someone who relies on "it verified"
I want the emitted contract compared with the program that I wrote
So that a compiler bug does not deploy a different contract from the one that was proved

## Problem Statement

The verifier checks the program *after* it is lowered to Reach.
If the lowering changes the meaning, the verifier proves things about the wrong program.
Goldens, unit tests and the playground stand between such a bug and a user. To see how well, I put nine bugs into a scratch copy of `Lower.hs`, one at a time:

| Bug in the lowering | Unit tests | Playground, with its 184 Foundry tests | Verum goldens (347) |
|---|---|---|---|
| **`delete m[k]` does nothing** | pass | pass | **pass** |
| `>=` becomes `>` | pass | pass | fail |
| `%` becomes `/` | pass | pass | fail |
| The guard of a `match` arm is ignored | fail | pass | fail |
| `<=` becomes `<` | pass | fail | not run |
| `m[k] = v` does nothing | pass | fail | not run |
| `checking` in a `reduce` case is dropped | pass | fail | not run |
| The `else` of an `if` statement is dropped | pass | fail | not run |
| The rule on who may call is dropped, with its proof | fail | fail | not run |

**The first one passes everything that I ran**, `check-verum-smartbugs.py` included. I did not run `check-verum-guards.py`; no playground program uses `delete`, so it could not notice.
A program where members `join` and `leave` then verifies with 33 theorems and no failures, and in Foundry a member who left is still a member.

There is no such bug in the compiler today. The point is that nothing would notice it.

The hand-written reference contracts do not solve this: each covers one program, and someone has to write it.
An interpreter covers every program in the part of the language that it supports.

## Can the simulator be reused?

**No.** I recommend a new interpreter. `hs/src/Reach/Simulator` has two disqualifying problems.

1. **It starts too late.** It runs the program after lowering, evaluation and linearization. A lowering bug is already in its input, so it would agree with the wrong contract.
2. **It has no idea of a refused call.** A false `check`, `enforce` or `require` is ignored, and the program carries on. Whether a call is accepted is the first thing to compare.

I ran parts of it, and read the rest:

| | Found by | What it does |
|---|---|---|
| `require(false)` | running | continues |
| `3 - 5` | running | `-2` |
| `UInt.max` | running | 2^64 - 1, also for Ethereum |
| `sqrt` | running | "Unhandled Primop" |
| A map over two arrays of 3 elements | running | returns **9** elements: every pair, not each position |
| Burning tokens | reading | sets the balance to `burned - balance` |
| Events | reading | ignored |
| Use | searching | no other module imports it, and no test covers it |

It could be repaired to look for bugs *after* the lowering. An interpreter of Verum finds those too, because it compares the source with the final Solidity.

## Solution Statement

### The interpreter

- One Haskell program, `hs/app/verum-interp`, with its modules in `lib/` there so that the tests can use them. It uses Verum's parser and syntax tree, and **nothing else of the compiler**.
- It is not part of `reachc`, and changes no compiler file. It adds an executable to `hs/package.open.yaml`.
- `UInt.max` is a parameter, so that Algorand's 64 bits can be added later.
- It is a direct reading of the [language reference](../docs/src/guide/verum-reference/index.md), and slow and simple on purpose.
- Where the reference does not say what happens, the code says so in a comment, and the reference is corrected in the same PR.

A call runs like this: bind the arguments, check the caller's rule, `checking` and the payment, run the block, then take the state from `next`. If a `check` or `enforce` is false, the call is refused and nothing changes.

### Proved claims are checked as well

The interpreter also evaluates every `assert`, `invariant` and refinement, and refuses to overflow, underflow or divide by zero.
If one of these fails in a verified program, **the verifier proved something false**. That is reported as a different finding from a difference with the Solidity.
This is cheap, and looks for the kind of bug that #120 fixed.

### The comparison

1. `reachc --sol` compiles the program. It must verify.
2. The interpreter makes random sequences of calls from a seed, runs them, and writes down each call and what should happen.
3. One Foundry test, the same for every program, replays them on the emitted contract.

Random amounts are mostly near ones that matter: the program's own numbers, its current state, one more, one less, 0 and `UInt.max`.

After each call it compares:

| | How |
|---|---|
| Acceptance | whether the call reverted. The deployment is compared too |
| Return value | exact bytes |
| Payments | the change in every account's balance |
| Balance | what the contract holds |
| State | every view, the public getter of each `Map` whose values are one word, and what later calls answer |

**Other state is only seen through later calls.** The state of a `reduce` is not read directly. The contract can return it, as bytes in an order that the compiler chooses, which the source does not say.

### What the prototype supports

| Supported | Not in the prototype |
|---|---|
| `UInt`, `Bool`, `Address`, tuples, records, data types | `Bytes`, digests, arrays |
| Functions, `if`, `match` with guards and nested patterns, pipes | `import` |
| `Map`: read, write, delete, reduce | |
| One publication at deployment, then `reduce` with `on api` cases | later steps by participants, `fork`, `call`, `loop` |
| ETH payments and transfers | tokens |
| `check`, `enforce`, `assert`, invariants, caller rules | `unknowable`, time limits |
| Views | events |

That covers levels 02, 03, 04, 10 and 11, and the treasury.
A new test program, in `examples/verum/foundry-test/`, uses what they miss: `delete`, `>=`, `%`, and guards in nested patterns.

**ETH only.** The meaning of a program is the same on Algorand, apart from the size of numbers. Replaying there needs a node or an AVM emulator for each call, which is a separate piece of work.

## Contract

**Risk**: R1. It adds a test tool, and changes nothing that is emitted. The worst consequence is false confidence, so the invariants are about that.

**Invariants**

1. The interpreter never uses `Reach.Verum.Lower`, `Reach.Eval` or anything after them. A test reads its imports.
2. A program that uses something unsupported is refused by name. It is never skipped, or run in part.
3. Agreement is not reported unless every function was accepted at least once. The counts of accepted and refused calls are printed.
4. The same seed gives the same calls. A difference prints the seed, and the calls that lead to it.
5. No program, test or claim is weakened to make the two agree. A difference is a finding, and I stop and report it.

**Refusals**: a program that does not verify, and a program with an unsupported construct. Both exit with an error before any call is made.

**Failure behaviour**: if `reachc`, the interpreter or Foundry fails, or the calls file is missing or empty, the script fails. No calls is a failure, not agreement.

## Rejected alternatives

- **Repair the simulator.** See above: it cannot see the lowering.
- **Interpret the lowered `.rsh`.** The same problem.
- **Compare with the Algorand backend.** Both backends start from the same lowered program.
- **Write the interpreter in another language, with its own parser.** It would also find parser bugs. But it is a third parser to maintain. The grammar check already compares what the two parsers accept, though not the trees that they build. I would reconsider this after the prototype.
- **Call the interpreter from Foundry while the test runs** (`ffi`). It would let tests run any command, and start a process for each call.
- **More goldens and unit tests only.** They show that the output has not changed, and a person must see that it was right. `delete` has goldens, for its uses in three programs, and they still passed.
- **A formal semantics.** Out of scope. The interpreter would be a good start.

## Step by Step Tasks

### 1. Failing test first
- Add the new test program, and the replay test with a short hand-written list of calls.
- Check that it passes on the compiler, and fails on the scratch compiler where `delete` does nothing.

### 2. The interpreter
- Expressions and patterns, then steps, then the calls and their random arguments.
- Unit tests with expected values written by hand from the language reference, including refused calls and unsupported constructs.

### 3. The script
- `scripts/check-verum-interpreter.sh` (now [`check-verum-differential.sh`](../research/verum/assurance/differential-testing.md)): compile, generate, replay, report. It should take about a minute.

### 4. Catch the bugs
- Run it with each of the nine bugs above, and report which it catches. The compiler with bugs stays out of the repository; the PR shows the changes.
- Also run it on the compiler from before #120, and report whether the check of proved claims finds that bug.

### 5. Documents
- `research/verum/compiler-correctness.md`, question 1; the capability matrix; `AGENTS.md`; the changelog.

## Negative cases

| Case | Must happen |
|---|---|
| `delete` does nothing in the lowering | a difference, with its seed and calls |
| A program that uses a token | refused, naming the token |
| A program that does not verify | refused before any call |
| A function that is never accepted | failure |
| An empty calls file | failure |
| A false invariant, given directly to the interpreter | reported as a false claim, not as a difference |

## Acceptance Criteria

1. **It catches the `delete` bug**, which all of those checks miss.
2. It reports which of the other eight it catches, with a reason for any that it does not.
3. The real compiler and the interpreter agree on the six playground programs and the new one, on at least 1,000 sequences in all. Any difference is reported before anything is changed.
4. Every negative case has a test.
5. No compiler file and no golden of an existing program changes.

## What it will still not cover

- **The parser**, which both sides share. If `a - b - c` were grouped wrongly, both would agree.
- A misreading of the language reference that I make in both places. I know the lowering, so I am not an independent reader.
- Everything in the right-hand column above, which includes tokens, time limits and commitments.
- Events, gas, and what other contracts do when they are called or paid.
- Agreement on random calls is evidence, and not a proof.

## Results

**The `delete` bug is caught**, on the first sequence. The compiler with the bug proves the same theorems as the correct one, and the comparison says "another state".

The unmodified compiler and the interpreter agree on all seven programs: 1,050 sequences by default, and 14,000 with another seed (167,604 calls accepted and 52,604 refused).

| Bug in the lowering | Comparison | Otherwise |
|---|---|---|
| `delete m[k]` does nothing | **caught** | |
| `>=` becomes `>` | caught | |
| `<=` becomes `<` | caught, in 4 programs | |
| `m[k] = v` does nothing | caught, in 3 programs | |
| The rule on who may call is dropped | caught, in 2 programs | the verifier refuses 2 others |
| `%` becomes `/` | caught, on an earlier version of the test program | the verifier refuses the final version |
| `checking` in a `reduce` case is dropped | not reached | the verifier refuses all 5 programs that it affects |
| The `else` of an `if` statement is dropped | not reached | the verifier refuses the one program that it affects |
| The guard of a `match` arm is ignored | not reached | the compiler refuses the program: a later arm can never match |
| *Added:* the names of a pattern are bound in reverse | caught | |
| *Added:* setting a view does nothing | caught | |

"Not reached" means that no contract was emitted, so there was nothing to compare. It does not show that the comparison would find such a bug in a program that still verified.

**The check of proved claims finds the kind of bug that #120 fixed.** The compiler from before it verifies a vault in ether that anyone can empty, with 148 theorems and no failures. The interpreter answers "a claim that the verifier proves is false", and lists the calls.

Two bugs were at first missed, because no program could tell the difference. The test program now has an `if` with an `else`, and an arm in which the order of two names matters. **The comparison only finds what some program shows.**

The default run takes about 10 seconds after the compiler is built.

## Decisions needed

1. **A new interpreter of the syntax tree, instead of repairing the simulator?** I recommend yes.
2. **Check proved claims while interpreting?** I recommend yes. It adds little, and looks for verifier bugs as well.
3. **Run it in CI?** I recommend not yet: only the interpreter's unit tests, which run with the others. Decide on the comparison after seeing how long it takes and whether it ever fails for no reason.
4. **Should `delete` get a behavioural test now?** The gap is real today. I recommend adding the new test program to the playground's Foundry tests in the same PR, so that CI covers `delete` whatever you decide in 3.
5. **What to do with the simulator?** It is unused code that looks usable. I recommend leaving it alone here, and deciding later whether to delete it.

## Work Breakdown

One PR. The interpreter, the replay and the test program are not useful apart.
Tokens, time limits, `call`, `loop` and participants' later steps would follow in separate PRs, if the prototype is worth continuing.
