# Regression matrix

Mistakes that were found in the verifier, or in what Verum refuses, and the programs that show that they stay corrected.

```bash
scripts/check-verum-regressions.py                 # all of them, in a few seconds
scripts/check-verum-regressions.py branch-range    # one
```

The data is in [regressions.json](regressions.json).
Each program is compiled with `--sol --no-smt-cache`, so no earlier answer of the solver is used.
The check reads the JSON diagnostics: the outcome, the category, which claims fail, and that the solver decided them.
It also checks that a refused program leaves no Solidity.
It does not compare the text of messages; the golden tests do.


**Status on 2027-01-02: 105 passed, 0 failed, 0 could not be checked.**

The last number counts missing tools and answers that never came.
It is never added to the passes, and makes the check fail.

A pair matters more than one program.
The refused program shows that a false claim is not proved, and its partner that a true one still is.

## Does it notice?

Some corrections were undone, one at a time, in a scratch copy of the compiler:

| Undone | Noticed by |
|---|---|
| The range of a value is assumed only on its path | `branch-range`, `narrowing` |
| Arithmetic is not moved out of a branch | `branch-range`, `narrowing`, `reduce-order` |
| A reduction is proved not to depend on order | `reduce-order` |
| Literals are told apart by all of their bytes | `literal-identity` |
| On Ethereum, the product of `muldiv` must fit | `muldiv-product` |
| `verifyMuldiv` is a claim that the contract checks | `muldiv-product` |
| The claims of an invariant are proved | `invariant-claims` |
| Nothing but its order is assumed of time | `block-time` |
| A truncating cast is taken to be a remainder, not the identity | `truncating-cast` (the released 0.1.24 accepts all three of its false claims) |

The other corrections were not undone here.

## The matrix

<!-- begin: written by scripts/check-verum-regressions.py --write -->
| Correction | Intended property | Commits | Program | Expected of the compiler | Expected when run |
|---|---|---|---|---|---|
| branch-range | That a calculation in a branch is in range says nothing about a path that does not take the branch. | `f130273` (#120), `e9c0d56` (#126) | [`sol_only_branch_range.rsh`](../../../hs/t/n/sol_only_branch_range.rsh) | refused: `assertion` (sub; add; mul; muldiv; cast; sub in a function; sub after &&; sub in a match) | nothing is emitted |
|  |  |  | [`branch_range_veri.rsh`](../../../hs/t/n/branch_range_veri.rsh) | refused: `assertion` (the sum never overflows) | nothing is emitted |
|  |  |  | [`branch_range_verum.verum`](../../../hs/t/n/branch_range_verum.verum) | refused: `assertion` (x is never less than y) | the interpreter finds the claim false |
|  |  |  | [`sol_only_branch_theft.rsh`](../../../hs/t/n/sol_only_branch_theft.rsh) | refused: `assertion` (nobody takes more than they have) | nothing is emitted |
|  |  |  | [`sol_only_branch_range.rsh`](../../../hs/t/y/sol_only_branch_range.rsh) | verifies |  |
|  |  |  | [`branch_range_veri.rsh`](../../../hs/t/y/branch_range_veri.rsh) | verifies |  |
|  |  |  | [`branch_range_verum.verum`](../../../hs/t/y/branch_range_verum.verum) | verifies |  |
| narrowing | A cast to a narrower integer in a branch does not prove that the value fits on every path. | `f130273` (#120) | [`sol_only_branch_range.rsh`](../../../hs/t/n/sol_only_branch_range.rsh) | refused: `assertion` (cast) | nothing is emitted |
|  |  |  | [`sol_only_branch_range.rsh`](../../../hs/t/y/sol_only_branch_range.rsh) | verifies |  |
| muldiv-product | On Ethereum, `muldiv` is accepted only if its product is proved to fit, and the contract checks a `verifyMuldiv` that the verifier assumes. | `cfce752` (#172) | [`sol_only_muldiv_product.rsh`](../../../hs/t/n/sol_only_muldiv_product.rsh) | refused: `arithmetic_overflow` (mul overflow) | nothing is emitted |
|  |  |  | [`sol_only_muldiv_quotient_guard.rsh`](../../../hs/t/n/sol_only_muldiv_quotient_guard.rsh) | refused: `arithmetic_overflow` (mul overflow) | nothing is emitted |
|  |  |  | [`muldiv_product_verum.verum`](../../../hs/t/n/muldiv_product_verum.verum) | refused: `arithmetic_overflow` (mul overflow) | nothing is emitted |
|  |  |  | [`sol_only_muldiv_product.rsh`](../../../hs/t/y/sol_only_muldiv_product.rsh) | verifies |  |
|  |  |  | [`index.rsh`](../../../examples/muldiv-bank/index.rsh) | verifies |  |
| constant-arithmetic | Arithmetic on two numbers of the program is accepted only if its exact result is a `UInt`, as for any other arguments. | `e7f8eb9` (#210) | [`constant_arith_verum.verum`](../../../hs/t/n/constant_arith_verum.verum) | refused: `arithmetic_overflow` (add overflow; sub wraparound) | nothing is emitted |
|  |  |  | [`sol_only_constant_arith.rsh`](../../../hs/t/n/sol_only_constant_arith.rsh) | refused: `arithmetic_underflow` (sub wraparound) | nothing is emitted |
|  |  |  | [`constant_arith_verum.verum`](../../../hs/t/y/constant_arith_verum.verum) | verifies |  |
| truncating-cast | A truncating cast `UInt(w, true)` is taken to be `w` modulo `UInt.max + 1`: it keeps only a value that fits, and shows neither that one fits nor anything that would follow. | `705609b` (#285) | [`verum_truncating_cast.verum`](../../../hs/t/n/verum_truncating_cast.verum) | refused: `assertion` (the cast keeps the value; a multiple of 2^64 is kept; mul overflow) | nothing is emitted |
|  |  |  | [`verum_truncating_cast.verum`](../../../hs/t/y/verum_truncating_cast.verum) | verifies |  |
| slice-overflow | In `BytesDyn.slice(d, start, n)`, `start + n` is not taken to fit in a `UInt`: a `start` for which it overflows is out of bounds. | `c76d6f4` (#289) | [`BytesDyn_slice_overflow.rsh`](../../../hs/t/n/BytesDyn_slice_overflow.rsh) | refused: `assertion` (BytesDyn.slice out of bounds) | nothing is emitted |
|  |  |  | [`BytesDyn_slice_bounds.rsh`](../../../hs/t/y/BytesDyn_slice_bounds.rsh) | verifies |  |
| reduce-order | A `Map.reduce` is accepted only if its result is proved not to depend on the order of the entries. | `f130273` (#120) | [`map_reduce_order.rsh`](../../../hs/t/n/map_reduce_order.rsh) | refused: `assertion` (Map.reduce must give the same result for every order of the entries) | nothing is emitted |
|  |  |  | [`sol_only_reduce_sum.rsh`](../../../hs/t/n/sol_only_reduce_sum.rsh) | refused: `invariant_not_preserved` (sum) | nothing is emitted |
|  |  |  | [`map_reduce_order.rsh`](../../../hs/t/y/map_reduce_order.rsh) | verifies |  |
|  |  |  | [`sol_only_reduce_sum.rsh`](../../../hs/t/y/sol_only_reduce_sum.rsh) | verifies |  |
| map-capture | A reduction that mentions a loop variable is computed again when the variable changes. | `8404118` (#38) | [`sol_only_map_capture.rsh`](../../../hs/t/n/sol_only_map_capture.rsh) | refused: `invariant_not_preserved` (all below cap) | nothing is emitted |
|  |  |  | [`sol_only_map_capture_init.rsh`](../../../hs/t/n/sol_only_map_capture_init.rsh) | refused: `invariant_not_preserved` (fold is 1000) | nothing is emitted |
|  |  |  | [`sol_only_map_capture.rsh`](../../../hs/t/y/sol_only_map_capture.rsh) | verifies |  |
| invariant-claims | An `enforce`, `require` or `verifyMuldiv` in an invariant is proved, because the contract does not check it. | `cfce752` (#172) | [`sol_only_invariant_enforce.rsh`](../../../hs/t/n/sol_only_invariant_enforce.rsh) | refused: `assertion` | nothing is emitted |
|  |  |  | [`sol_only_invariant_require.rsh`](../../../hs/t/n/sol_only_invariant_require.rsh) | refused: `assertion` | nothing is emitted |
|  |  |  | [`sol_only_invariant_verify.rsh`](../../../hs/t/n/sol_only_invariant_verify.rsh) | refused: `assertion` (muldiv overflow) | nothing is emitted |
|  |  |  | [`verum_invariant_enforce.verum`](../../../hs/t/n/verum_invariant_enforce.verum) | refused: `assertion` (n is 7) | the interpreter finds the claim false |
|  |  |  | [`sol_only_invariant_claims.rsh`](../../../hs/t/y/sol_only_invariant_claims.rsh) | verifies |  |
| block-time | Nothing is known about the time of a step, except that it is not before the step before it. | `243466e` (#182) | [`time_lock.verum`](../../../hs/t/n/time_lock.verum) | refused: `assertion` (only the Host is paid; add overflow) | nothing is emitted |
|  |  |  | [`time_between_steps.rsh`](../../../hs/t/n/time_between_steps.rsh) | refused: `assertion` (a later block; at most one block later; at most a second later) | nothing is emitted |
|  |  |  | [`time_first_step.rsh`](../../../hs/t/n/time_first_step.rsh) | refused: `assertion` (the first block; in 1970) | nothing is emitted |
|  |  |  | [`time_loop.rsh`](../../../hs/t/n/time_loop.rsh) | refused: `assertion` (a later block) | nothing is emitted |
|  |  |  | [`time_loop_last.rsh`](../../../hs/t/n/time_loop_last.rsh) | refused: `invariant_not_preserved` (last is not after the step before) | nothing is emitted |
|  |  |  | [`time_order.rsh`](../../../hs/t/y/time_order.rsh) | verifies |  |
|  |  |  | [`verum_time_reduce.verum`](../../../hs/t/y/verum_time_reduce.verum) | verifies |  |
| class-members | Each publication of a participant class comes from a member with private values of its own. | none: always required | [`class_two_members.rsh`](../../../hs/t/n/class_two_members.rsh) | refused: `honest_requirement` (same) | nothing is emitted |
|  |  |  | [`class_conflict.rsh`](../../../hs/t/n/class_conflict.rsh) | refused: `honest_requirement` (nonsense) | nothing is emitted |
|  |  |  | [`class_local.rsh`](../../../hs/t/n/class_local.rsh) | refused: `assertion` (mine) | nothing is emitted |
|  |  |  | [`class_members.rsh`](../../../hs/t/y/class_members.rsh) | verifies |  |
| did-publish | `didPublish` has an answer for each participant, and for each member of a class, and `true` only for the one that sent. | none: always required | [`did_publish_members.rsh`](../../../hs/t/n/did_publish_members.rsh) | refused: `honest_requirement` (same) | nothing is emitted |
|  |  |  | [`did_publish_conflict.rsh`](../../../hs/t/n/did_publish_conflict.rsh) | refused: `honest_requirement` (nonsense) | nothing is emitted |
|  |  |  | [`did_publish.rsh`](../../../hs/t/y/did_publish.rsh) | verifies |  |
| honest-senders | What a participant assumes is used only for its own local code, and after a publication that it made. | `11b7673` (#256) | [`honest_conflict.rsh`](../../../hs/t/n/honest_conflict.rsh) | refused: `honest_requirement` (x is small) | nothing is emitted |
|  |  |  | [`honest_other.rsh`](../../../hs/t/n/honest_other.rsh) | refused: `honest_requirement` (p is 2) | nothing is emitted |
|  |  |  | [`honest_local.rsh`](../../../hs/t/n/honest_local.rsh) | refused: `assertion` (x is below 3) | nothing is emitted |
|  |  |  | [`honest_api.rsh`](../../../hs/t/n/honest_api.rsh) | refused: `assertion` (q is small) | nothing is emitted |
|  |  |  | [`honest_same.rsh`](../../../hs/t/n/honest_same.rsh) | refused: `assertion` (q is small; q is 1) | nothing is emitted |
|  |  |  | [`honest_api_commit.rsh`](../../../hs/t/n/honest_api_commit.rsh) | refused: `assertion` (p is small) | nothing is emitted |
|  |  |  | [`honest_api_value.rsh`](../../../hs/t/n/honest_api_value.rsh) | refused: `assertion` (r is small; p is 2) | nothing is emitted |
|  |  |  | [`honest_callers.rsh`](../../../hs/t/y/honest_callers.rsh) | verifies |  |
|  |  |  | [`honest_possible.rsh`](../../../hs/t/y/honest_possible.rsh) | verifies |  |
|  |  |  | [`honest_on_off.verum`](../../../hs/t/y/honest_on_off.verum) | verifies |  |
| literal-identity | Two literals are equal to the solver only if all of their bytes are. | `0280dba` (#128) | [`literal_collision.rsh`](../../../hs/t/n/literal_collision.rsh) | refused: `assertion` (Bytes; BytesDyn; StringDyn) | nothing is emitted |
|  |  |  | [`literal_equality.rsh`](../../../hs/t/y/literal_equality.rsh) | verifies |  |
| unknowable | A false claim that a secret is `unknowable` is refused. | `09ea237` (#87), `8886ed3` (#217) | [`verum_unknowable_consensus.verum`](../../../hs/t/n/verum_unknowable_consensus.verum) | refused: `information_leak` | nothing is emitted |
|  |  |  | [`verum_unknowable_from_some.verum`](../../../hs/t/n/verum_unknowable_from_some.verum) | refused: `information_leak` | nothing is emitted |
|  |  |  | [`verum_unknowable_is_some.verum`](../../../hs/t/n/verum_unknowable_is_some.verum) | refused: `information_leak` | nothing is emitted |
|  |  |  | [`verum_unknowable_local.verum`](../../../hs/t/n/verum_unknowable_local.verum) | refused: `information_leak` | nothing is emitted |
|  |  |  | [`verum_unknowable_local_hash.verum`](../../../hs/t/n/verum_unknowable_local_hash.verum) | refused: `information_leak` | nothing is emitted |
|  |  |  | [`unknowable_duplicate.rsh`](../../../hs/t/n/unknowable_duplicate.rsh) | refused: `information_leak` | nothing is emitted |
|  |  |  | [`verum_unknowable_duplicate.verum`](../../../hs/t/n/verum_unknowable_duplicate.verum) | refused: `information_leak` | nothing is emitted |
|  |  |  | [`verum_unknowable_duplicate_branch.verum`](../../../hs/t/n/verum_unknowable_duplicate_branch.verum) | refused: `information_leak` | nothing is emitted |
|  |  |  | [`verum_unknowable_duplicate_consensus.verum`](../../../hs/t/n/verum_unknowable_duplicate_consensus.verum) | refused: `information_leak` | nothing is emitted |
|  |  |  | [`verum_unknowable_duplicate_later.verum`](../../../hs/t/n/verum_unknowable_duplicate_later.verum) | refused: `information_leak` | nothing is emitted |
|  |  |  | [`verum_unknowable_ok_commitment.verum`](../../../hs/t/y/verum_unknowable_ok_commitment.verum) | verifies |  |
|  |  |  | [`verum_unknowable_ok_mixed.verum`](../../../hs/t/y/verum_unknowable_ok_mixed.verum) | verifies |  |
|  |  |  | [`verum_unknowable_ok_two_calls.verum`](../../../hs/t/y/verum_unknowable_ok_two_calls.verum) | verifies |  |
|  |  |  | [`verum_unknowable_ok_checked.verum`](../../../hs/t/y/verum_unknowable_ok_checked.verum) | verifies |  |
|  |  |  | [`verum_unknowable_ok_duplicate.verum`](../../../hs/t/y/verum_unknowable_ok_duplicate.verum) | verifies |  |
| who-may-call | Every function of an `api` says who may call it, and a proof that two owners agreed cannot be left to one. | `f8ab173` (#112) | [`verum_api_missing.verum`](../../../hs/t/n/verum_api_missing.verum) | refused: `verum_syntax_or_refusal` | nothing is emitted |
|  |  |  | [`verum_api_rule_missing.verum`](../../../hs/t/n/verum_api_rule_missing.verum) | refused: `verum_syntax_or_refusal` | nothing is emitted |
|  |  |  | [`verum_api_not_participant.verum`](../../../hs/t/n/verum_api_not_participant.verum) | refused: `verum_syntax_or_refusal` | nothing is emitted |
|  |  |  | [`verum_api_rule_not_caller.verum`](../../../hs/t/n/verum_api_rule_not_caller.verum) | refused: `verum_syntax_or_refusal` | nothing is emitted |
|  |  |  | [`verum_api_by_allowing.verum`](../../../hs/t/n/verum_api_by_allowing.verum) | refused: `verum_syntax_or_refusal` | nothing is emitted |
|  |  |  | [`verum_api_anyone_allowing.verum`](../../../hs/t/n/verum_api_anyone_allowing.verum) | refused: `verum_syntax_or_refusal` | nothing is emitted |
|  |  |  | [`10-multisig-treasury/rejected-one-owner.verum`](../../../examples/verum/10-multisig-treasury/rejected-one-owner.verum) | refused: `assertion` (two owners agreed) | the interpreter finds the claim false |
|  |  |  | [`foundry-test/caller-rules.verum`](../../../examples/verum/foundry-test/caller-rules.verum) | verifies |  |
| dropped-refinement | A refinement that Reach would ignore or assume is refused or proved, and never dropped. | `b147250` (#106) | [`verum_refine_array.verum`](../../../hs/t/n/verum_refine_array.verum) | refused: `verum_syntax_or_refusal` | nothing is emitted |
|  |  |  | [`verum_refine_map.verum`](../../../hs/t/n/verum_refine_map.verum) | refused: `verum_syntax_or_refusal` | nothing is emitted |
|  |  |  | [`verum_refine_some.verum`](../../../hs/t/n/verum_refine_some.verum) | refused: `refinement_violation` | nothing is emitted |
|  |  |  | [`verum_refine_value.verum`](../../../hs/t/n/verum_refine_value.verum) | refused: `verum_syntax_or_refusal` | nothing is emitted |
|  |  |  | [`verum_refine_proved.verum`](../../../hs/t/y/verum_refine_proved.verum) | verifies |  |
| silent-replacement | A spread cannot silently replace a field, and `==` compares only values of one type. | `2c398f0` (#110), `4aa2297` (#54) | [`verum_spread_record.verum`](../../../hs/t/n/verum_spread_record.verum) | refused: `verum_syntax_or_refusal` | nothing is emitted |
|  |  |  | [`verum_eq_bool_number.verum`](../../../hs/t/n/verum_eq_bool_number.verum) | refused: `invalid_program` | nothing is emitted |
|  |  |  | [`verum_neq_number_bool.verum`](../../../hs/t/n/verum_neq_number_bool.verum) | refused: `invalid_program` | nothing is emitted |
|  |  |  | [`verum_spread_order.verum`](../../../hs/t/y/verum_spread_order.verum) | verifies |  |
|  |  |  | [`verum_eq_types.verum`](../../../hs/t/y/verum_eq_types.verum) | verifies |  |
| api-result-once | A path returns an API call's result at most once: `k(r)` does not end the block, so a second `k` is refused at its line, not left to replace the first result. | `6c89602` (#287) | [`verum_api_k_twice_if.verum`](../../../hs/t/n/verum_api_k_twice_if.verum) | refused: `invalid_program` | nothing is emitted |
|  |  |  | [`verum_api_k_twice_seq.verum`](../../../hs/t/n/verum_api_k_twice_seq.verum) | refused: `invalid_program` | nothing is emitted |
|  |  |  | [`verum_api_k_twice_fork.verum`](../../../hs/t/n/verum_api_k_twice_fork.verum) | refused: `invalid_program` | nothing is emitted |
|  |  |  | [`verum_api_k_twice_reduce.verum`](../../../hs/t/n/verum_api_k_twice_reduce.verum) | refused: `invalid_program` | nothing is emitted |
|  |  |  | [`Err_Api_Returned_Twice.rsh`](../../../hs/t/n/Err_Api_Returned_Twice.rsh) | refused: `invalid_program` | nothing is emitted |
|  |  |  | [`verum_api_k_once.verum`](../../../hs/t/y/verum_api_k_once.verum) | verifies |  |
|  |  |  | [`api_return_once.rsh`](../../../hs/t/y/api_return_once.rsh) | verifies |  |
| verification-cannot-be-weakened | A program cannot turn arithmetic verification off, or assume what it should prove. | none: always required | [`verum_setoptions_arith.verum`](../../../hs/t/n/verum_setoptions_arith.verum) | refused: `verum_syntax_or_refusal` | nothing is emitted |
|  |  |  | [`verum_assume.verum`](../../../hs/t/n/verum_assume.verum) | refused: `verum_syntax_or_refusal` | nothing is emitted |
| mandatory-claims | The claims that every program must prove are still made, and the interpreter finds a run that makes each of these false. | none: always required | [`02-calculator/rejected-average.verum`](../../../examples/verum/02-calculator/rejected-average.verum) | refused: `arithmetic_overflow` (add overflow) | the interpreter finds the claim false |
|  |  |  | [`03-health/rejected-overheal.verum`](../../../examples/verum/03-health/rejected-overheal.verum) | refused: `refinement_violation` (refinement on `hp`) | the interpreter finds the claim false |
|  |  |  | [`11-village-granary/rejected-no-members.verum`](../../../examples/verum/11-village-granary/rejected-no-members.verum) | refused: `division_by_zero` (div by zero) | the interpreter finds the claim false |
|  |  |  | [`merchant-treasury/rejected-overspend.verum`](../../../examples/verum/merchant-treasury/rejected-overspend.verum) | refused: `insufficient_balance` (balance sufficient for transfer) | the interpreter finds the claim false |
|  |  |  | [`merchant-treasury/index.verum`](../../../examples/verum/merchant-treasury/index.verum) | verifies |  |
|  |  |  | [`merchant-treasury/corrected.verum`](../../../examples/verum/merchant-treasury/corrected.verum) | verifies |  |
| solver-undecided | A claim that the solver does not decide is not proved: nothing is emitted. | none: always required | [`02-calculator/index.verum`](../../../examples/verum/02-calculator/index.verum) | refused: undecided, `unknown`, with a solver that answers `unknown` | nothing is emitted |
|  |  |  | [`02-calculator/index.verum`](../../../examples/verum/02-calculator/index.verum) | refused: undecided, `timeout`, with a solver that runs out of time | nothing is emitted |
|  |  |  | [`02-calculator/index.verum`](../../../examples/verum/02-calculator/index.verum) | refused: `environment`, with a solver that is not there | nothing is emitted |
|  |  |  | [`02-calculator/index.verum`](../../../examples/verum/02-calculator/index.verum) | verifies |  |
<!-- end -->
