# Evidence: five implementations on 25 seeds

Recorded on 2026-12-28, with compiler 0.1.17.
[production-correspondence.md](../../formal/production-correspondence.md) explains what connects the model and the compiler.
This is the report of one experiment.

## Question and hypothesis

Verum has a parser, a reference interpreter, a model in Lean, a verifier, and contracts that `reachc --sol` emits.
**Do they agree on programs and calls that nobody chose?**

The hypothesis is that they do.
One counterexample refutes it.
Any number of agreements does not prove it.

## Method

Two experiments, both by [`scripts/verum-correspondence.py`](../../../../scripts/verum-correspondence.py).

**Functions.**
For each seed, `scripts/verum_functions.py` writes three programs of 20 functions from two numbers to one:

| Kind | Functions | Why |
|---|---|---|
| `claims` | may fail | Does the verifier refuse those that do? |
| `guarded` | a `checking` block refuses exactly what would fail | The verifier must prove them, and then the contract can be run |
| `called` | the same, and they call three others | Calls, and conditions that are not known until they are followed |

They use `+ - * / %`, comparisons, `and`, `or`, `not`, `if`, `let`, `assert`, `check` and calls.
Each is called with each pair of 0, 1, 2, 7, 2^64 − 1, 2^64, 2^128 − 1, 2^128, 2^255 − 1, 2^255, 2^256 − 2 and 2^256 − 1.
The production parser reads the program once, and the interpreter and the model take what it gives.
Then the model must give the result of the interpreter, the verifier must not prove what the interpreter shows to be false, and the contract must do what the interpreter does.

**Protocols.**
For each seed, the interpreter makes 100 sequences of up to 16 calls for the merchant treasury and for the coordination example, good and bad calls mixed.
Before each accepted call that pays, the same call is put in while the recipient refuses money.
After every call the interpreter, the model and the contract are compared: [what, and how](../../formal/production-correspondence.md#what-is-compared-after-each-call-of-a-protocol).

| | |
|---|---|
| Independent variables | the seed; the kind of program; the arguments; the implementation; and, in the comparison with 0.1.16, the compiler |
| Controlled | the source and the parser's tree, the arguments, the versions below, 20 seconds of Z3 for each claim, the rules of `paris` |
| Measured | the outcome of each comparison |

| Outcome | Means |
|---|---|
| `AGREEMENT` | the two did the same |
| `SEMANTIC_DISAGREEMENT` | they did not, or a false claim was proved |
| `EXPECTED_REJECTION` | the verifier refuses a function, and the interpreter shows arguments for which it fails |
| `UNEXPECTED_REJECTION` | it refuses, and no such arguments were found |
| `UNSUPPORTED` | one side does not have a construct |
| `SOLVER_UNKNOWN`, `TIMEOUT` | Z3 did not decide |
| `INFRASTRUCTURE_FAILURE` | a tool failed, or a result is missing |

A function that the verifier refuses is not run on an EVM, and not counted there.
If the solver gives arguments, the interpreter tries them before the refusal is called expected.

## Toolchain

| | |
|---|---|
| `reachc` | 0.1.17 (`91f4af2`), the released binary for macOS |
| Lean | 4.37.1 |
| Z3 | 4.12.5 |
| solc | 0.8.26+commit.8a97fa7a, via IR, optimizer with 1 run |
| Foundry | 1.10.1 |
| Machine | Apple M5 Pro, 15 cores, 24 GB, macOS 26.6.2 on arm64 |
| Seeds | 1 to 25 |

The digests of the binaries, the commit of the scripts and the digest of each program are in the JSON files.

## Results

No disagreement was seen, and no result is missing.

### Functions

It took 464 seconds with nine programs at a time.

| | `claims` | `guarded` | `called` | All |
|---|---|---|---|---|
| Programs | 25 | 25 | 25 | 75 |
| Functions | 500 | 500 | 500 | 1500, of which 1492 are different |
| Cases, interpreter and model | 72 000 | 72 000 | 72 000 | 216 000 |
| — of them `AGREEMENT` | 72 000 | 72 000 | 72 000 | **216 000** |
| Verifier: `AGREEMENT` | 85 | 498 | 474 | 1057 |
| Verifier: `EXPECTED_REJECTION` | 414 | 0 | 0 | 414 |
| Verifier: `UNEXPECTED_REJECTION` | 1 | 2 | 26 | 29 |
| Calls on an EVM | — | 71 712 | 68 256 | 139 968 |
| — of them `AGREEMENT` | — | 71 712 | 68 256 | **139 968** |
| — accepted by both | — | 39 093 | 21 917 | 61 010 |
| Claims proved for the programs that ran | — | 108 058 | 165 563 | 273 621 |
| `SEMANTIC_DISAGREEMENT`, `UNSUPPORTED`, `SOLVER_UNKNOWN`, `TIMEOUT`, `INFRASTRUCTURE_FAILURE` | 0 | 0 | 0 | **0** |

The 29 functions that are refused without a reason are one limitation of `reachc`.
Each has a check that no arguments pass, and then an operation on constants that is not a `UInt`.
[What it is, and why it is not corrected](../../formal/production-correspondence.md#what-it-found).
They are marked `known` in the results, and were not run on an EVM.
Any other unexpected refusal makes the script fail.

Z3 proves of each that no call passes its checks.

The 25 seeds were run four times, because the script was corrected in between.
In the first run two programs were not compared, and in the third one was not, because the script did not find out which function a refusal was about.
A review also found that it could miss a false proof if a function that others call failed too, and that it took a refusal for harmless on the word of the 144 pairs; now it asks for each such function alone, and for a proof.
No run had a disagreement, and the results of all programs that were compared are the same in each.

### Protocols

It took 45 seconds.

| | Merchant treasury | Coordination | Both |
|---|---|---|---|
| Sequences | 2500 | 2500 | 5000 |
| — interpreter and contract: `AGREEMENT` | 2500 | 2500 | **5000** |
| — interpreter and model: `AGREEMENT` | 2469 | 2381 | **4850** |
| — deployment refused, so there is nothing to give the model | 31 | 119 | 150 |
| Calls after the deployment | 52 867 | 19 928 | 72 795 |
| — accepted | 30 607 | 4856 | 35 463 |
| — refused by the caller's right, the state, the time, a check, the payment | 8897 | 12 636 | 21 533 |
| — refused by a recipient | 13 363 | 2436 | 15 799 |
| Stored states in which every variable was found | 33 076 | 4934 | 38 010 |

Of the 2500 sequences of the coordination example, 1662 ended with the deadline, 508 with a cancellation and 133 with an execution; 78 were still open, and 119 never began.

### 0.1.16 and 0.1.17

The same functions of seeds 1 to 5, and the [regression cases](../../assurance/regression-matrix.md):

| | 0.1.16 | 0.1.17 |
|---|---|---|
| Programs that could be compared | 9 of 15 | 15 of 15 |
| — the compiler stopped with an internal error, `divide by zero` | 6 | 0 |
| Disagreements in the others | 0 | 0 |
| Regression cases that pass | 72 of 74 | 74 of 74 |

The two regression cases and the six programs are the mistake with [arithmetic on two numbers](../../formal/production-correspondence.md#what-it-found) that 0.1.17 corrects.
In these programs 0.1.16 stopped, which is safe.
That it also proved false claims is known from the regression cases, and not from these seeds.

## The baseline

Before anything was changed, the [recorded experiment](../../formal/production-correspondence.md#what-is-compared) of 0.1.17 was repeated with its own scripts.
Every number is as it was recorded, and no expected result was changed.

| | Recorded | Again |
|---|---|---|
| Functions, and cases | 58, 4698 | 58, 4698 |
| Calls on an EVM | 1620 | 1620 |
| Accepted, refused | 924, 696 | 924, 696 |
| Claims proved of `random-guarded` | 4131 | 4131 |
| Sequences of the four models | 175 | 175 |
| Functions that the verifier refuses | 8 of 18, 15 of 20 | the same |
| Programs of the differential check that agree | 17 of 17 | 17 of 17 |
| Regressions of the verifier | 74 of 74 | 74 of 74 |
| Disagreements | 0 | 0 |

The proofs, with the independent check, took 45 seconds, and the differential check 18.
Foundry was 1.10.1 here, and CI has 1.11.0.

## Threats to validity

* **Shared parts.** All five have the parser in common, so none would notice a mistake in it. The interpreter, the model and the generator were written by the same people, who can have misunderstood the language in the same way.
* **The programs are not typical.** They are pure functions of two numbers. They have no records, no `match`, no refinements, no `Map`, no tokens and no `muldiv`. At most one operation of each is hard for the solver.
* **The arguments are chosen.** Twelve numbers around powers of two find mistakes at limits. A mistake for one particular other number would not be found.
* **The calls are not independent.** 144 calls of one function are not 144 experiments, and functions of one seed are alike. So no rate of mistakes, and no confidence interval, can be given.
* **Two protocols**, of one `reduce` each. Both were known while the script was written.
* **One machine, and one EVM**, that of Foundry.
* **Claims are told apart by kind.** If one function fails in two places with, say, an underflow, and the verifier reports only one, this is not noticed.
* **The harness** can be wrong. `--self-test` plants faults: a changed contract, a false claim that is not reported, a solver that gives up, a missing guard, a recipient that does not refuse, a state that is stored wrongly. Each must get its outcome. They are the faults that somebody thought of.

Zero disagreements do not show that the implementations are equivalent.

## Reproduce it

With `reachc` 0.1.17 and `verum-interp` in `PATH` (or in `REACHC` and `INTERP`), and Z3, solc, Foundry and elan:

```bash
scripts/verum-correspondence.py --self-test
JOBS=9 scripts/verum-correspondence.py functions 1 25 out
scripts/verum-correspondence.py protocol 1 25 out
```

A seed gives the same programs and calls everywhere.
Seconds differ, and so can what Z3 decides in 20 of them.
CI runs the self-test and seed 1 for each pull request, and all of this once a week, on Linux with the compiler of that commit. It keeps the results as `verum-correspondence-*`.

| File | Has |
|---|---|
| [functions.json](functions.json) | for each program: seed, kind, digest, outcomes, findings |
| [protocol.json](protocol.json) | for each protocol: outcomes, why calls were refused, and which words of the state are which variable |
| [protocol-sample.jsonl](protocol-sample.jsonl) | six of the 5000 sequences, with the initial state, each call, what was expected, what the contract did, and the final state. The model has no column of its own: `modelDiffers` is what it did otherwise, or `null` |
| [functions-0.1.16.json](functions-0.1.16.json) | seeds 1 to 5 with the compiler before |
