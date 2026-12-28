# The model and the production compiler

Status on 2026-12-28, for `verum-core/1` and compiler 0.1.17.

The [proof matrix](proof-matrix.md) says what is proved of the model.
This document says what connects the model to `reachc`, what kind of evidence each connection is, and where there is none.

**No theorem here is about `reachc`, and the compiler is not formally verified.**

## The two pipelines

```text
program.verum
   │  Reach.Verum.Lexer, Reach.Verum.Parser          used by both: one syntax tree
   ├──────────────────────────────┐
   │ production                   │ model
   ▼                              ▼
Reach.Verum.Lower              verum-interp syntax          writes the tree as JSON
Reach.Eval, Linearize          Import.lean                  reads it as `Verum.Fn`
Reach.Verify, Z3               Fn.check, Expr.supported     tests, before anything is run
Reach.Optimize, EPP            Verum.eval                   what it means
Reach.Connector.ETH_Solidity   Verum.compile                code for the stack machine
solc, EVM                      Verum.Target.run
```

They meet at the syntax tree, and again where results are compared.
Nothing in the model describes a stage on the left.

## What is compared

In each row, the same functions, arguments and expected results are used in every column.

| Fixture | Functions | Interpreter = model | Interpreter = contract on an EVM | False claims are not proved by `reachc` |
|---|---|---|---|---|
| `expressions` | 18, by hand | 1458 cases | not run: `reachc` refuses the program | exactly the 8 functions with a failure |
| `random-claims` | 20, seed 1 | 1620 cases | not run: `reachc` refuses the program | all 15 functions with a failure |
| `random-guarded` | 20, seed 1 | 1620 cases | 1620 calls: 924 accepted, 696 refused | none fails, and `reachc` proves 4131 claims |
| `random-called` | 20, seed 1, that call 3 others | 1620 cases | 1620 calls: 600 accepted, 1020 refused | none fails, and `reachc` proves 6776 claims |
| `calculator-theorems`, `rejected-average-theorems` | 5 that theorems are about | equal as syntax trees | [`check-verum-differential.sh`](../assurance/differential-testing.md) | `reachc` accepts the first program and refuses the second |
| the four protocols | hand-written models | 175 sequences | the same script | |
| `treasury-refusals`, `coordination-refusals` | the same two models, with recipients that refuse to be paid | 125 sequences | 1418 calls, 244 of them refused by a recipient | |

Each function is called with each pair of these nine numbers: 0, 1, 2, 7, 2^128 − 1, 2^128, 2^255, 2^256 − 2 and 2^256 − 1.
There were no disagreements and no unsupported cases on the recorded seed after the [correction below](#what-it-found).
On an Apple laptop `check` takes 1 second, `verifier` 22, `evm` 19, and the model 2.

The random functions use `+ - * / %`, comparisons, `and`, `or`, `not`, `if`, `let`, `assert`, and calls.
Some are written with no more parentheses than the grammar needs, so that precedence is tested.
`scripts/verum_functions.py` makes them, and knows nothing about what they mean.
In `random-guarded`, a `checking` block refuses exactly what would fail, so the verifier has to prove everything and the contract can be run.
At most one operation of each function is hard for the solver, so that a run ends.

## Many seeds, and whole histories

`scripts/verum-correspondence.py` does this for 25 seeds, and the [report](../evidence/correspondence/README.md) has the method, the results and their limits.
It has two parts.

* **Functions**: 1500 random functions, each called with 144 pairs of numbers, by the interpreter and the model. The verifier judges each, and the contract makes the same calls for 972 of them. Of the others, 500 may fail and so are only for the verifier, and `reachc` refuses 28.
* **Protocols**: 5000 sequences of calls on the treasury and the coordination example, by the interpreter, the model and the contract.

No disagreement was found.
That is a statement about these cases, and not about all programs.

### What is compared after each call of a protocol

| | Interpreter and model | Interpreter and contract |
|---|---|---|
| Accepted or refused | yes, and why | yes; not why |
| Who the participants are, the phase, the accounting, the deadline | every state variable, by name | every state variable while the program is open, [as below](#how-the-states-are-matched). After the end the contract has none, so there only the payments and the end are compared |
| What is held, and paid to whom | every account | every account |
| The answer | yes | yes |
| The end | yes | yes |
| After a refused call | nothing has changed | nothing has changed, in the whole stored state too |

Before each accepted call that pays somebody, the same call is made while that account refuses money.
It must be refused and change nothing, and the original must then do what it did without it.
In the model this is a theorem, `Contract.play_skip`, and for the contract it is a test.

### How the states are matched

The representations differ, so they are made comparable like this, and in no other way.

* An account of the interpreter, such as `Merchant`, is a fixed address on the EVM. A block number of the interpreter is an offset from the block of the deployment.
* A number is one word. A `Bool` is 0 or 1. A phase is the place of its name in the `enum` that `reachc` writes, which has the names in alphabetical order.
* `reachc` decides where a variable is stored, and does not say where. So the script does not assume it. It looks for a word that was equal to the variable after **every** accepted call, in all sequences. If there is none, that is a disagreement. If two variables share a word, so that they could be confused, the run fails. A word that only happened to be equal every time would not be noticed.
* The contract stores the variables that the next step needs, as `abi.encode` writes them, and the number of the step. `_reachCurrentState()` gives both. Nothing in the comparison reads the names in the emitted Solidity but those of the `enum`s.
* A deployment that is refused has no model, because the model begins after it. It is compared between the interpreter and the contract, and counted apart.

## What it found

On 2026-12-28 the 25 seeds found no wrong result, and one program that is refused though nothing is wrong with it:

```verum
on api Ops.never() checking { check(3 <= 1) } as k { k(1 - 3); next () }
```

No call passes the check, so all claims hold and Z3 proves them.
For each such function the script has Z3 prove that no call does; otherwise it is not taken for this limitation.
`Reach.Optimize` computes `1 - 3` without a limit all the same, and the backend refuses the literal `-2` with `RC0000`.
Nothing is emitted, so this is safe, and a function that can never be called is of no use.
It is recorded in `hs/t/n/never_passes_constant.verum`, counted as `UNEXPECTED_REJECTION`, and not corrected, because the change would be in a high-risk part of the compiler and would make nothing safer.

The rest of this section is about 2026-12-27.

The first random programs made `reachc` 0.1.16 fail.
The evaluator computed an operation on two literals with integers that have no limits, and made no claim about it.

| Program | Before | Specification, interpreter and model |
|---|---|---|
| `(3 - 7) + 9` | accepted, as 5 | underflow |
| `assert(3 - 7 < 0)` | proved | underflow |
| `if 3 - 7 < 1 { a } else { b }` | accepted, as `a` | underflow |
| `7 / 0`, `7 % 0` | the compiler stopped with an internal error, and emitted nothing | division by zero |

The [language reference](../../../docs/src/guide/verum-reference/index.md) says that these operations are checked, and [the guarantees](../../../docs/src/guide/verum-guarantees/index.md) that this is always proved.
So the compiler was wrong, and not the model.
Only operations on two numbers that are known when the program is compiled were affected; a negative result that reached the backend was already refused.
No contract is known to have been wrong because of it.

Now such an operation is computed early only if its exact result is a `UInt`; otherwise its ordinary claim is made, and fails.
`hs/t/n/constant_arith_verum.verum`, `hs/t/n/sol_only_constant_arith.rsh` and `hs/t/y/constant_arith_verum.verum` keep it so, as does `constant-arithmetic` in the [regression matrix](../assurance/regression-matrix.md).
No golden output that existed changed.

One more difference was in the comparison itself.
`reachc` lists a failed claim once, even if two functions make it, for example when both come to `false`.
The script asks about such a function by itself.

## The theorem

```lean
theorem Verum.Fn.check_correct {f : Fn}
    (hf : f.check = true) (hs : f.body.supported = true) :
    ∃ c, compile .guarded f.layout f.body = some c ∧
      ∀ ρ s, Conforms ρ f.params → Matches f.layout ρ s →
        ∃ r, Eval ρ f.body r ∧ (∀ r', Eval ρ f.body r' → r' = r) ∧ Observes s r (run c s)
```

If a function passes two tests that can be run, then for **all** arguments of its types it has exactly one result, a value or a classified failure, and its guarded code in the research compiler gives that result.
`Import.lean` refuses a program if one of its functions fails either test.
So this holds of each function in the first four rows of the table, as the production parser read it.

What it does not say:

* that `reachc` gives this result. That is what the cases compare, for the arguments that were tried;
* that the exporter and `Import.lean` are right. They are read and tested, and not proved;
* that Lean's kernel ran the two tests: compiled code did.

It rests on `infer_complete`, which was an open obligation: the type checker finds every type that there is.
Its hypothesis `e.armed` says that each `match` has an arm, and `armed_needed` shows that it is needed.

## Eight questions

1. **Which constructs have a definition in Lean?** See the coverage below, and [Verum Core](../../../specs/verum-core-semantics.md#what-is-modelled).
2. **Does the Lean compiler model the intermediate programs of `reachc`?** No. It goes from the core to a stack machine in one step. It models the *scheme* of `reachc --sol`: prove, then leave out the tests.
3. **Which steps are represented only by the abstract machine?** Lowering, evaluation, linearization, optimization, projection, Solidity, `solc` and the EVM: all of them.
4. **Which assumptions connect the two?** That the parser is right; that the interpreter and the model mean the same where they were not compared; that Z3 and its encoding establish `Verified`; that what was seen on some calls holds for others.
5. **What is transcribed by hand?** The bodies of `Verum/Examples/Inventory.lean`, `Treasury.lean` and `Coordination.lean`. Those of `Calculator.lean` are too, but are now compared with the parser's tree. The 18 functions of `expressions` were, and now are read.
6. **Where can the two drift apart?** In the three transcriptions; in the meaning of a construct that no fixture has; and in the definitions of `Verum/Core`, which only the fixtures check.
7. **Which tests notice?** The table under [What notices a change](#what-notices-a-change).
8. **What was the smallest improvement?** To read the production parser's tree instead of transcribing it. It adds no intermediate language and no second compiler.

## What notices a change

| Change | Noticed by | In CI |
|---|---|---|
| The parser reads a function in another way | `verum-lean-fixtures.py check`: the recorded tree differs | `ci.yml` |
| A program that a theorem is about changes | the same, and `verum-fixtures` for the transcription | `ci.yml`, `verum-lean.yml` |
| The interpreter gives another result | `check` | `ci.yml` |
| The model gives another result | `verum-fixtures` | `verum-lean.yml` |
| `reachc` proves a false claim of these functions | `verum-lean-fixtures.py verifier` | `ci.yml` |
| The contract does something else on these calls | `verum-lean-fixtures.py evm` | `ci.yml` |
| The model or the contract does something else when a recipient refuses | the fixtures `*-refusals` | `verum-lean.yml`, `ci.yml` |
| Any of these, on 25 seeds | `verum-correspondence.py` | `ci.yml`: one seed for each pull request, and all once a week and by hand |
| A principal theorem says less | `lake comparator` against `Statements.lean` and `StatementsProtocol.lean` | `verum-lean.yml` |
| An axiom or an unfinished proof | `Tests/Audit.lean` | `verum-lean.yml` |
| **The parser and the specification disagree** | nothing here: everything shares the parser | |

`check-verum-lean.sh` tests the checks: 37 wrong fixtures, among them a swapped branch, `<=` for `<` and a missing `checking`, two theorems with one more assumption, and a definition that asks for more, must each be refused.
`verum-correspondence.py --self-test` plants faults for each outcome that it can give.

## Coverage

*Read* means that the model takes the construct from the production parser.
*Tested* means compared with the contract, by the fixtures or by [the differential check](../assurance/differential-testing.md).

| Construct | Meaning in Lean | Research compiler | Read | Z3 | Tested on an EVM |
|---|---|---|---|---|---|
| `UInt`, `Bool`, `()` literals, `UInt.max` | yes | yes | yes | yes | yes |
| `+ - * / %` | yes | yes | yes | yes | yes |
| `< <= > >= == !=` on `UInt`, `==` on `Bool` | yes | yes | yes | yes | yes |
| `and`, `or`, `not`, `if` | yes | yes | yes | yes | yes |
| `let` with a name, pure functions | yes | yes | yes | yes | yes |
| `assert` | yes | yes | yes | yes | yes, that it is proved |
| `check`, `checking` on arguments | yes | yes | yes | run-time test | yes |
| Records, data types, `match` | yes | **no** | **no** | yes | differential check |
| API steps, payments, transfers, deadlines, rollback | two contracts, by hand | no | no | yes | differential check |
| Maps | to replay level 04 | no | no | yes | differential check |
| `parallel`, `fork`, `loop`, tokens, views, events, commitments, refinements | no | no | no | yes | some, by the differential check |
| Remote calls, `Contract.evmRead` | no | no | no | assumed answers | own tests |
| Algorand | no | no | no | yes | own tests |

`Import.lean` refuses by name what it does not read.
Nothing is left out in silence.

## Inventory of theorems

| Class | Means |
|---|---|
| MODEL_PROVED | Lean's kernel accepts it, of the model |
| IMPLEMENTATION_PROVED | proved of the code of `reachc`. **There is nothing in this class** |
| DIFFERENTIALLY_TESTED | two implementations agree on the cases tried |
| RUNTIME_ENFORCED | the contract tests it |
| ASSUMED, UNSUPPORTED, UNKNOWN | as they say |

Every theorem below is MODEL_PROVED and uses no axiom but `propext`, `Classical.choice` and `Quot.sound`, or fewer.
The files are in [`lean/Verum`](lean/Verum).
"Relation" is the class of the same property in production, and by what.

| Category | Theorem | File | Says | Assumes | Relation | Limits |
|---|---|---|---|---|---|---|
| Checked arithmetic | `Verum.arith_iff`, `Verum.arith_in_range` | `Proofs/Arithmetic` | an operation is that of natural numbers, or fails for the right reason | — | DIFFERENTIALLY_TESTED: fixtures, EVM | 256 bits; not Algorand's 64 |
| Expression evaluation | `Verum.eval_iff`, `Verum.stuck_iff` | `Proofs/Correspondence` | the evaluator computes the relation | — | DIFFERENTIALLY_TESTED: fixtures | for patterns both use the same function |
| Determinism | `Verum.eval_deterministic` | `Proofs/Determinism` | a result is unique | — | UNKNOWN | |
| Type safety | `Verum.type_preservation`, `Verum.progress` | `Proofs/TypeSafety` | a value of the type or a classified failure, never stuck | `Conforms ρ Γ` | UNKNOWN | core only |
| Type checker | `Verum.infer_sound`, `Verum.infer_complete`, `Verum.infer_iff`, `Verum.type_unique`, `Verum.Fn.check_iff` | `Proofs/TypeChecker` | it accepts just what has a type, which is unique | each `match` has an arm | UNKNOWN: nothing relates it to Reach's checker | stricter than `reachc` on nested patterns |
| Compiler simulation | `Verum.compile_correct`, `Verum.compile_reflects`, `Verum.compile_total` | `Compiler/Correctness` | guarded code does what the source says | `Matches Δ ρ s`; the last two, a type | UNKNOWN | **the research compiler** |
| Semantic preservation | `Verum.verified_erasure`, `Verum.compile_erased_correct` | `Compiler/Correctness` | code without tests does the same if verified | `Verified Γ e`, or `Holds ρ e` | ASSUMED of Z3; DIFFERENTIALLY_TESTED on `random-guarded` | the same |
| | `Verum.erasure_needs_verification` | `Compiler/Correctness` | the hypothesis is needed | — | | one example |
| | `Verum.Fn.check_correct` | `Compiler/Correctness` | [above](#the-theorem) | two tests | DIFFERENTIALLY_TESTED on the functions read | the same |
| Protocol transitions | `Verum.Protocol.Contract.call_iff`, `Verum.Protocol.Contract.step_deterministic`, `Verum.Protocol.Contract.terminal_no_step` | `Protocol/Transitions` | a call has one outcome, and none is accepted after the end | the same recipients | DIFFERENTIALLY_TESTED: four programs | one `reduce` |
| Payment accounting | `Verum.Protocol.Contract.Step.conserves` | `Protocol/Transitions` | a step makes and destroys no money | the list has everybody involved | DIFFERENTIALLY_TESTED: balances | no fees, no tokens |
| | `Verum.Protocol.Contract.play_accounting` | `Protocol/History` | the same over any list of calls, refused ones among them | — | DIFFERENTIALLY_TESTED: 5000 sequences | no fees, no tokens |
| Rollback | `Verum.Protocol.Contract.play_skip` | `Protocol/History` | a call that is not accepted can be left out anywhere: the same world and payments at the end | — | DIFFERENTIALLY_TESTED: 15799 calls that a recipient refuses, put into recorded sequences | rests on the next row |
| | `Verum.Protocol.Contract.rejected_preserves` | `Protocol/Transitions` | a refused call changes nothing | — | RUNTIME_ENFORCED by the EVM | **follows from the definition** |
| Specific contracts | `Verum.Treasury.treasury_invariant_preserved`, `Verum.Treasury.withdrawal_authority`, `Verum.Treasury.no_fault` | `Examples/Treasury` | balance = treasury, in every reachable world | no ether is forced in | Z3 proves it of the program; RUNTIME_ENFORCED for the caller | transcribed by hand |
| | `Verum.Treasury.lifetime_accounting` | `Examples/Lifetime` | from the start, all that was paid in was paid to the merchant or is there | — | DIFFERENTIALLY_TESTED | the same |
| | `Verum.Coordination.reward_paid_once` | `Examples/Lifetime` | from the start, nothing is paid while the job is open, and just the reward when it is over | — | DIFFERENTIALLY_TESTED | the same |
| | `Verum.Coordination.executed_accepted`, `Verum.Coordination.reward_accounting`, `Verum.Coordination.no_fault` | `Examples/Coordination` | only what both accepted is executed | — | the same | the same |
| | `Verum.Calculator.average_correct`, `Verum.Calculator.average_verified`, `Verum.Calculator.badAverage_not_verified` | `Examples/Calculator` | `average` is the mean and never fails; `(a + b) / 2` can | — | DIFFERENTIALLY_TESTED; **the function is the parser's** | |

The audit covers every declaration of `Verum`, and not only these: 3593, of which 1740 are theorems, most of them made by Lean itself.
There is no `sorry`, `admit`, `sorryAx`, `native_decide`, `unsafe`, `partial` or axiom of our own.
`verified_erasure` is not vacuous: `average_verified` gives an instance of its hypothesis, and `badAverage_not_verified` something that does not satisfy it.

## Statements apart from proofs

The organisation of the Lean work for [EIP-8141](https://github.com/ethereum/EIPs/commit/3004121604ba5500c51d9fc0b44bea6742a23873) was studied, and not its cryptography.

| Practice there | Here before | Now |
|---|---|---|
| Statements in a file of their own, with `sorry` | Statement and proof together | [`Statements.lean`](lean/Statements.lean), for eleven theorems |
| `lake comparator` checks each proof against its statement, with a list of axioms | An audit of axioms; nothing noticed a statement that changed | The same tool, with the same three axioms |
| The model runs the test vectors of the Python reference | Fixtures of the interpreter, on functions transcribed by hand | The functions are read too |
| Lean pinned; a dependency pinned by revision | Lean pinned; no dependency | Unchanged |
| The reference was restructured to resemble the model | — | Not adopted: `reachc` should not change shape for a model |
| A sandbox around the proofs | — | Not adopted: it is for proofs by somebody who is not trusted |

A change that makes a theorem weaker must now change `Statements.lean` too, where a reviewer sees it.
That file writes out predicates like `Observes` again, so that they cannot become weaker either.
It imports the language and the research compiler, so a change of those is noticed only by the fixtures.
[`StatementsProtocol.lean`](lean/StatementsProtocol.lean) does the same for four theorems about protocols: `play_skip`, `play_accounting`, `lifetime_accounting` and `reward_paid_once`.
The others about protocols are in neither.

## Reproduce it

```bash
scripts/check-verum-lean.sh                 # needs elan
scripts/check-verum-lean.sh --independent   # and a checker that shares no code with Lean's
scripts/verum-lean-fixtures.py check        # needs verum-interp
scripts/verum-lean-fixtures.py verifier     # needs reachc, z3 and solc
scripts/verum-lean-fixtures.py evm          # and forge
scripts/verum-lean-fixtures.py explore 7    # all of it, on other functions; needs lake too
scripts/verum-correspondence.py --self-test          # does the comparison notice what it should?
scripts/verum-correspondence.py functions 1 25 out   # 10 minutes with JOBS=9 on 15 cores
scripts/verum-correspondence.py protocol 1 25 out    # under a minute
```

Seeds 1 to 25 were compared on 2026-12-28 without a disagreement.
With `reachc` as it was before the correction, seed 2 fails.

## Outstanding, by priority

1. **Validate the lowering of these functions.** For each compile, compare the Reach that `Reach.Verum.Lower` writes with the tree, by a validator that is proved. It would be the first theorem about an output of `reachc`. The tree that is now exported is its input.
2. **Contracts from the core.** The treasury's bodies as expressions of the core with transfers, read by `Import.lean`. Then the theorems about it are about the program, and one transcription is gone.
3. **Records, data types and `match`** in the exporter's reader and in the research compiler.
4. **The verifier's claims.** A model of what `Reach.Verify` asks, to show that it implies `Verified`. The mistake above was a claim that was never made, which no check of Z3's answers would find.
5. **Z3's answers**, by certificates or a second solver.
6. **A second parser**, or a grammar that both are tested against, because all evidence shares this one.

## Optional, and not part of this work

* The verifier could list where each repeated claim was made, and not only count them.
* `Reach.Optimize` computes on literals without a limit too. What it is given has been claimed already, so nothing is known to be wrong, but one function for both would be easier to review.
