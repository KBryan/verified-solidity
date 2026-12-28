# Proof matrix

Status on 2026-12-28, for `verum-core/1` and compiler 0.1.17.
[production-correspondence.md](production-correspondence.md) says more about the last column.

| Class | Means |
|---|---|
| KERNEL_CHECKED | A theorem of the model that Lean's kernel accepts |
| EXECUTABLE_MODEL | Defined and run, without a theorem |
| DIFFERENTIALLY_TESTED | Agrees with another implementation on recorded cases |
| ASSUMED | Taken as true |
| UNSUPPORTED | Not in the model |
| OPEN | Should be proved, and is not |

"Production correspondence" says what connects the theorem to the compiler.
It is never a proof.
*Fixtures* are cases recorded from the reference interpreter; *EVM* means that the interpreter agrees with the emitted Solidity on the same program and calls.

Unless the table says otherwise, each theorem is about all expressions of Verum Core, and has no assumption but its own hypotheses.
All of them use only the axioms `propext`, `Quot.sound` and `Classical.choice`, or fewer; `Tests/Audit.lean` has the list.

## Language

| Property | Scope | Status | Lean theorem | Assumptions | Production correspondence |
|---|---|---|---|---|---|
| Checked arithmetic is that of natural numbers, or fails for the right reason | `+ - * / %` on 256 bits | KERNEL_CHECKED | `arith_iff`, `arith_unique` | None | Fixtures, 81 pairs for each operator; the verifier fails to prove just the operators that can fail |
| A result is in range | the same | KERNEL_CHECKED | `arith_in_range` | None | the same |
| An operation succeeds under its precondition | the same | KERNEL_CHECKED | `checkedAdd_ok` and four others | the precondition | the same |
| Failures of arithmetic are obligations, and not refusals | the same | KERNEL_CHECKED | `arith_failure_is_obligation` | None | `reachc --sol` rejects |
| The evaluator computes the relation | core | KERNEL_CHECKED | `eval_iff`, `stuck_iff` | None | Fixtures |
| A result is unique | core | KERNEL_CHECKED | `eval_deterministic` | None | — |
| A value has the type of its expression | well typed | KERNEL_CHECKED | `type_preservation` | the environment has the types of the context | — |
| Evaluation is never stuck | well typed | KERNEL_CHECKED | `progress`, `progress_closed` | the same | — |
| The type checker accepts only what has a type | core | KERNEL_CHECKED | `infer_sound`, `Fn.check_sound` | None | none with `reachc`'s checker |
| Bindings do not change others, or what does not use them | core | KERNEL_CHECKED | `lookup_other`, `eval_unused_binding`, `eval_shadow` | None | `reachc` refuses shadowing |
| A branch that is not taken has no effect | `if`, `and`, `or` | KERNEL_CHECKED | `ite_ignores_untaken`, `and_short_circuit`, `or_short_circuit` | None | Fixtures `both`, `either`, `distance` |
| An assertion that holds can be left out | core | KERNEL_CHECKED | `assert_erasable` | the assertion holds | — |
| A match that covers its type chooses an arm | patterns of the core | KERNEL_CHECKED | `cover_selects`, `match_progress` | well typed | Fixtures `inventory` |
| Exactly one arm is chosen | the same | KERNEL_CHECKED | `evalArms_deterministic` | None | the same |
| The type checker accepts all that has a type | core | KERNEL_CHECKED | `infer_complete`, `infer_iff` | each `match` has an arm; `armed_needed` shows why | none with `reachc`'s checker |
| A type is unique | the same | KERNEL_CHECKED | `type_unique` | the same | — |

## Compiler

About the research compiler, and not about `reachc`.

| Property | Scope | Status | Lean theorem | Assumptions | Production correspondence |
|---|---|---|---|---|---|
| Guarded code preserves values and failures | no records, data types or `match` | KERNEL_CHECKED | `compile_correct` | the stack holds the environment | the tests are the formulas of `stdlib_reach.sol` |
| What guarded code does has its cause in the source | the same, well typed | KERNEL_CHECKED | `compile_reflects` | the same | — |
| Code without tests is right if no obligation fails | the same | KERNEL_CHECKED | `compile_erased_correct` | `Holds ρ e` | the scheme of `reachc --sol` |
| For verified expressions the two do the same | the same, well typed | KERNEL_CHECKED | `verified_erasure` | `Verified Γ e` | the same |
| Without verification they need not | `0 - 1` | KERNEL_CHECKED | `erasure_needs_verification` | None | the same |
| Every supported expression is compiled | the same, well typed | KERNEL_CHECKED | `compile_total` | None | — |
| A function that passes two tests has one result for all arguments, and its guarded code gives it | no records, data types or `match` | KERNEL_CHECKED | `Fn.check_correct` | `Fn.check`, `Expr.supported`, which are run | `Import.lean` tests both for each function of the production parser |
| Both agree with the evaluator when run | 78 functions, 6318 cases; and [1500 functions, 216000 cases](../evidence/correspondence/README.md) | DIFFERENTIALLY_TESTED | | | Fixtures `expressions`, `random-claims`, `random-guarded`, `random-called`; the last two also on an EVM |
| Z3 proves only what is true | `reachc` | ASSUMED | | | [`compiler-correctness.md`](../compiler-correctness.md); no claim that a fixture shows to be false is proved |
| The lowering of Verum to Reach preserves meaning | `reachc` | OPEN | | | tested only |
| Records, data types and `match` | research compiler | UNSUPPORTED | | | |

## Programs

About hand-written models of four programs of `examples/verum`.
Those of level 02 are compared with the syntax tree of the production parser.

| Property | Scope | Status | Lean theorem | Assumptions | Production correspondence |
|---|---|---|---|---|---|
| `average` is the mean for all inputs, and never fails | level 02 | KERNEL_CHECKED | `Calculator.average_correct`, `average_verified` | None | Fixtures, EVM |
| Its erased code is right for all inputs | level 02, research compiler | KERNEL_CHECKED | `Calculator.average_machine` | None | — |
| `(a + b) / 2` is not verified | `rejected-average.verum` | KERNEL_CHECKED | `Calculator.badAverage_not_verified` | None | `reachc` rejects it |
| Using any item succeeds | level 04 | KERNEL_CHECKED | `Inventory.use_total` | None | Fixtures, EVM |
| A match without an arm for `Sword` has no type | `rejected-missing-case.verum` | KERNEL_CHECKED | `Inventory.missingCase_untyped` | None | `reachc` rejects it |

## Protocols

For every contract of the model:

| Property | Scope | Status | Lean theorem | Assumptions | Production correspondence |
|---|---|---|---|---|---|
| The judgement and what runs it agree | all | KERNEL_CHECKED | `Contract.call_iff` | None | — |
| A call has one outcome | all | KERNEL_CHECKED | `Contract.step_deterministic` | the same recipients | — |
| A rejected call changes nothing | all | KERNEL_CHECKED | `Contract.rejected_preserves` | fees are not modelled | Fixtures, EVM |
| Nothing is accepted after the end | all | KERNEL_CHECKED | `Contract.terminal_no_step` | None | Fixtures, EVM |
| **A call that is not accepted can be left out, wherever it is** | any list of calls | KERNEL_CHECKED | `Contract.play_skip` | the same | Calls that a recipient refuses, put into sequences: fixtures, EVM |
| **What is held at the end is what was held, and paid in, less what was paid out** | any list of calls | KERNEL_CHECKED | `Contract.play_accounting` | fees are not modelled | Fixtures, EVM |
| A step creates and destroys no money | all | KERNEL_CHECKED | `Contract.Step.conserves` | the list has everybody who pays or is paid | Fixtures compare each balance |

`rejected_preserves` follows at once from how the model is defined: undoing is what the EVM does, and is an assumption here.

Merchant treasury, in all worlds that can be reached:

| Property | Status | Lean theorem | Assumptions | Production correspondence |
|---|---|---|---|---|
| It starts with nothing | KERNEL_CHECKED | `init_invariant` | the contract is empty at first | Fixtures, EVM |
| A deposit, and a withdrawal, keep balance = treasury | KERNEL_CHECKED | `deposit_preserves`, `withdrawal_preserves` | None | Fixtures, EVM |
| **Balance = treasury, always** | KERNEL_CHECKED | `treasury_invariant_preserved` | no ether is forced in | Z3 proves it of the program |
| **From the start, all that was paid in was paid to the merchant or is still there** | KERNEL_CHECKED | `lifetime_accounting` | any calls, refused ones among them | Fixtures, EVM |
| Only the merchant withdraws | KERNEL_CHECKED | `withdrawal_authority`, `others_cannot_spend` | None | Fixtures, EVM |
| The treasury falls by what the merchant is paid | KERNEL_CHECKED | `spend_effect` | None | Fixtures, EVM |
| No obligation fails | KERNEL_CHECKED | `no_fault` | None | `reachc` accepts the program |
| The merchant can take everything out | KERNEL_CHECKED | `merchant_can_empty` | **the merchant accepts payments** | — |

Coordination, in all worlds that can be reached:

| Property | Status | Lean theorem | Assumptions | Production correspondence |
|---|---|---|---|---|
| Ready means that both accepted | KERNEL_CHECKED | `ready_accepted` | None | Fixtures, EVM |
| Executed means that both accepted | KERNEL_CHECKED | `executed_accepted` | None | Fixtures, EVM |
| Only a ready job is executed | KERNEL_CHECKED | `execution_needs_ready` | the reward is in range | Fixtures, EVM |
| Nothing follows the end | KERNEL_CHECKED | `terminal_no_step` | None | Fixtures, EVM |
| The reward is held until the end, and nothing after it | KERNEL_CHECKED | `reward_accounting` | None | Fixtures, EVM |
| **From the start, nothing is paid while the job is open, and exactly the reward when it is over** | KERNEL_CHECKED | `reward_paid_once` | any calls, refused ones among them | Fixtures, EVM |
| An accepted execution pays each worker its share | KERNEL_CHECKED | `execution_pays` | None: it follows that both took it | Fixtures, EVM |
| No obligation fails | KERNEL_CHECKED | `no_fault` | None | `reachc` accepts the program |
| A ready job can be executed | KERNEL_CHECKED | `execute_enabled` | **all recipients accept**; before the deadline | — |
| If recipients refuse, money can stay for ever | KERNEL_CHECKED | `no_liveness` | every recipient refuses | — |
| A job is always settled in the end | OPEN | | needs fairness and willing recipients | — |
| Conformance with ERC-8001 | UNSUPPORTED | | | the example is smaller than the standard |

## Capabilities

| Capability | Lean model | Proof | Production correspondence |
|---|---|---|---|
| Expressions on `UInt` and `Bool` | yes | meaning, types, compilation | Fixtures, verifier |
| Records, data types, `match` | yes | meaning and types, no compilation | Fixtures |
| Pure functions | yes | meaning, types, compilation | Fixtures |
| `assert`, `check` | yes | meaning, types, compilation | Fixtures, verifier |
| API steps, payments, rollback, deadlines | yes | general theorems, two programs | Fixtures, EVM |
| Recipients that refuse | yes | included in the theorems | Fixtures `*-refusals`, EVM |
| Callers without funds | yes | included in the theorems | Lean tests only: the interpreter assumes that they have them |
| Maps | only to replay level 04 | none | Fixtures |
| Refinement types, `parallel`, `fork`, `loop`, tokens, views, events, commitments | no | none | none |

## Assurance matrix

The tables above are about the model.
This one is about what a user of `reachc` gets, and says how strong the evidence for it is.

| Class | Means |
|---|---|
| FORMALLY_PROVED_MODEL | Lean's kernel accepts a theorem about the model. It says nothing of `reachc` |
| FORMALLY_PROVED_IMPLEMENTATION | A theorem about the code of `reachc`, or about what it wrote. **Nothing is in this class** |
| DIFFERENTIALLY_TESTED | Two implementations agree on the cases that were tried |
| INTEGRATION_TESTED | Tests with an expected result, on what `reachc` emits |
| RUNTIME_ENFORCED | The contract tests it, and reverts |
| ASSUMED | Taken as true |
| UNSUPPORTED | Not there |
| UNKNOWN | Nothing says that it holds |

What Z3 proves of one program is in none of these classes: it is a proof about Reach's intermediate program, if [the claims and Z3 are right](../compiler-correctness.md), which is ASSUMED.

| Guarantee | Classes | Evidence | What is missing |
|---|---|---|---|
| Checked arithmetic | FORMALLY_PROVED_MODEL, DIFFERENTIALLY_TESTED | `arith_iff`; [25 seeds](../evidence/correspondence/README.md) at the limits of 2^64, 2^128, 2^255 and 2^256 | Emitted code has no test for `+ - *` when it runs. It rests on Z3 and the claims, which are ASSUMED. `muldiv` is not in the model |
| Refinement enforcement | INTEGRATION_TESTED; UNSUPPORTED in the model | [03-health](../../../examples/verum/03-health) and its rejected variant; the differential check | A refinement that Reach would assume is refused |
| Pattern matching | FORMALLY_PROVED_MODEL, DIFFERENTIALLY_TESTED | `cover_selects`, `evalArms_deterministic`; fixtures `inventory`; the differential check | The random functions have no `match`; the model does not compile it |
| Conditional evaluation | FORMALLY_PROVED_MODEL, DIFFERENTIALLY_TESTED | `ite_ignores_untaken`, `and_short_circuit`; the 25 seeds; `array-read-in-branch` in the [regressions](../assurance/regression-matrix.md) | Arrays are not in the model |
| Type inference | FORMALLY_PROVED_MODEL; UNKNOWN for `reachc` | `infer_sound`, `infer_complete`, `type_unique` | Nothing relates it to Reach's checker |
| Expression evaluation | FORMALLY_PROVED_MODEL, DIFFERENTIALLY_TESTED | `eval_iff`, `eval_deterministic`; the 25 seeds | Constructs [outside the fixtures](production-correspondence.md#coverage) |
| Compiler lowering | DIFFERENTIALLY_TESTED | calls on the contract: the 25 seeds and the [differential check](../assurance/differential-testing.md) of 17 programs. `Fn.check_correct` is about the research compiler only | A validator that is proved |
| State transitions | FORMALLY_PROVED_MODEL, DIFFERENTIALLY_TESTED | `call_iff`, `terminal_no_step`; 5000 sequences with every state variable while the program is open; 17 programs through what can be seen | The models are transcribed by hand |
| Payment accounting | FORMALLY_PROVED_MODEL, DIFFERENTIALLY_TESTED | `play_accounting`, `lifetime_accounting`, `reward_paid_once`; every balance after each call | Tokens and fees are not modelled |
| Authority checks | RUNTIME_ENFORCED, FORMALLY_PROVED_MODEL, INTEGRATION_TESTED | a `require` on the caller; `withdrawal_authority`; `Authority.t.sol` | Whether the program names the right account |
| Rollback | RUNTIME_ENFORCED, DIFFERENTIALLY_TESTED | the EVM reverts; the stored state, balances and views after each refused call. `play_skip` says what follows in the model, where undoing is a definition | — |
| Timing assumptions | ASSUMED, DIFFERENTIALLY_TESTED | time is a block number; the block before, at and after each deadline: `Liveness.t.sol`, the interpreter | How long a block takes, and who orders calls |
| Deployment dependencies | INTEGRATION_TESTED | `vr_deploys`; the gate `deployedApps` and `--evidence` of [`check-mainnet-readiness.py`](../mainnet/README.md#deployment) | What a deployed contract then does is ASSUMED, in `vr_assumptions` |
| Solidity generation | DIFFERENTIALLY_TESTED | the same calls as for lowering | All other programs |
| Bytecode generation | INTEGRATION_TESTED, ASSUMED | the tests run exactly the bytecode of the report; two compiles and a clean checkout give the same | `solc` itself |
| EVM execution | ASSUMED | Foundry's EVM, and Anvil with the rules of `paris`, `prague` and `osaka` | A formal semantics of the EVM, and other clients |
