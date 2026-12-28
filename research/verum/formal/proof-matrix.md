# Proof matrix

Status on 2026-12-27, for `verum-core/1` and compiler 0.1.16.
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
| Both agree with the evaluator when run | 58 functions, 4698 cases | DIFFERENTIALLY_TESTED | | | Fixtures `expressions`, `random-claims`, `random-guarded`; the last also on an EVM |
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
| A step creates and destroys no money | all | KERNEL_CHECKED | `Contract.Step.conserves` | the list has everybody who pays or is paid | Fixtures compare each balance |

`rejected_preserves` follows at once from how the model is defined: undoing is what the EVM does, and is an assumption here.

Merchant treasury, in all worlds that can be reached:

| Property | Status | Lean theorem | Assumptions | Production correspondence |
|---|---|---|---|---|
| It starts with nothing | KERNEL_CHECKED | `init_invariant` | the contract is empty at first | Fixtures, EVM |
| A deposit, and a withdrawal, keep balance = treasury | KERNEL_CHECKED | `deposit_preserves`, `withdrawal_preserves` | None | Fixtures, EVM |
| **Balance = treasury, always** | KERNEL_CHECKED | `treasury_invariant_preserved` | no ether is forced in | Z3 proves it of the program |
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
| Recipients that refuse; callers without funds | yes | included in the theorems | Lean tests only: the interpreter assumes neither |
| Maps | only to replay level 04 | none | Fixtures |
| Refinement types, `parallel`, `fork`, `loop`, tokens, views, events, commitments | no | none | none |
