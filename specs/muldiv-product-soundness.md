# Feature: `muldiv` is verified as the contract computes it

Status on 2026-12-26: **implemented** (steps 1 to 7), and not merged. A person has to approve it.

This describes a flaw that can be exploited in deployed contracts. Publish it with the fix, and not before: do not push it, or open an issue with its contents, until then.

## Feature Description

On Ethereum, `muldiv(a, b, c)` is `unsafeMul(a, b) / c`, and the multiplication wraps at 2^256.
The verifier computes the product exactly. So it can prove a claim that is false of the contract.

`verifyMuldiv`, which the reference recommends as the guard, has a fault of its own: in a consensus step the verifier assumes it when participants are dishonest, and the contract never checks it.

This plan corrects both, so that a verified program again has the properties that were proved, wherever it uses `muldiv`, `veriMuldiv` or `verifyMuldiv`.

## User Story

As a developer who deploys what `reach sol` calls verified
I want claims about `muldiv` to hold of the emitted contract
So that nobody can take money by making a product overflow

## Problem Statement

### A. The product is not claimed to fit

`make_var_'` in `hs/src/Reach/Eval/Core.hs` makes two claims for a verified `MUL_DIV`:

- before it, that the divisor is more than 0 (`chkDiv`, line 2704);
- after it, that the **quotient** is at most `UInt.max` (`chkMul`, line 2742).

Nothing claims that `a * b` is at most `UInt.max`. That is right for Algorand, which has a 128-bit product (`mulw`, `divw`), and wrong for Ethereum.

### B. `verifyMuldiv` in a consensus step is assumed, and not enforced

It becomes `DLE_VerifyMuldiv` with `CT_Require`. With dishonest participants, `doClaim` in `Verify/SMT.hs` only assumes such a claim, because the contract is meant to check it.
`EraseLogic.hs` (line 72) then removes every `DLE_VerifyMuldiv`, so the contract does not. An ordinary `require` stays.

```reach
A.only(() => { const x = declassify(interact.x); verifyMuldiv(x, 2, 1); });
A.publish(x);
verifyMuldiv(x, 2, 1);
assert(x <= UInt.max / 2, "x is small");   // No failures! The contract accepts any x
```

### Where the bug report needs correcting

The exploit in the report is real. Three of its statements are not, and the first changes the fix:

| The report | What the code does |
|---|---|
| Attach `DLE_VerifyMuldiv`: `(a*b)/c <= UInt.max` is "equivalently `a*b <= UInt.max`" | They are not equivalent. For `muldiv(x, 2, 2)` the first is `x <= UInt.max`, which always holds. **The proposed fix would reject neither the reproducer nor the bank.** |
| Only the divisor is checked | The quotient is too, by `chkMul`, so the proposed claim is there already |
| The `verifyMuldiv` statement is sound | It bounds the quotient, not the product, and has fault B |

Also, plain `muldiv` is `PV_Veri` when arithmetic is verified and `PV_Safe` otherwise; `sprimToPrim` never gives it `PV_None`.
So fault A is not only in `--sol`: it is in any program for Ethereum with `verifyArithmetic`, and in `veriMuldiv` always.

### Evidence

Measured on 2026-12-26 with the compiler at 36e3763, solc 0.8.26 and z3 4.12.5.
"Prototype" is a scratch build with the fix below. "Refused" means `mul overflow` fails.

| Program (`--sol`) | Now | Prototype |
|---|---|---|
| `muldiv(x, 2, 2)`, with `assert(q == x)` | verifies, 15 theorems | refused |
| the same with `veriMuldiv` | verifies, 15 theorems | refused |
| the same, after `verifyMuldiv(x, 2, 2)` in an API (the proposed fix, by hand) | **verifies**, 16 theorems | refused (claim A alone) |
| the same with `safeMuldiv` | verifies, emits `safeMul` | verifies |
| the same, after `enforce(x <= UInt.max / 2)` | verifies | verifies |
| `examples/verified-bank` with a cost of `muldiv(amt, 2, 2)` | verifies, 70 theorems | refused |
| the example of fault B | verifies, no check in the contract | verifies, and the contract has the check |

In Foundry, on that bank as emitted now: a victim deposits 10 ether, a thief deposits 2^255 for 0 wei and withdraws the 10 ether. The reports of the first and third programs, and of the example of fault B, have `vr_verified: true` and no `vr_assumptions`.

I rebuilt the bank myself. `Bank.verum`, which the report mentions, is not in this repository.

### C. Claims in a loop invariant are assumed, and not enforced

The independent review of the fix found this, and it is wider than `muldiv`.
An invariant is only for the verifier. But `doClaim` assumes each `enforce`, `require` and `verifyMuldiv` in it, as if the contract checked them. So this proves anything:

```verum
fn seven(n: UInt) -> Bool { enforce(n == 7, "n is 7"); true }
reduce (n = 7) invariant balance() == 0 and seven(n) while true { ... }   // n == 7 is proved for any n
```

It is in the released compiler. Rule 2 below alone made it worse for `verifyMuldiv`, because what is assumed became stronger.

## Solution Statement

1. **Claim the product.** For a verified `MUL_DIV`, if the program is compiled for Ethereum, also claim `b == 0 || a <= UInt.max / b`. This is the claim that `*` already makes (`verifyMul`), so reuse it, and its message `mul overflow`.
2. **Make `verifyMuldiv` an ordinary claim.** Give it the same condition, and make it a `DLE_Claim` of the kind it has now (`assume`, `require`, `enforce` or `assert`). A `require` is then in the contract, like any other. For a program only for Algorand, the condition stays that the quotient fits, computed in `UInt256`.
3. **Prove the claims of an invariant.** Where an invariant is proved (`B_Prove`: the loop is entered or continued), `enforce` and `require` are claims to prove. Where it is assumed, they may be too, for the same reason. The condition of `while` is in the contract, so it does not change.
4. **Say so** in the reference, the guarantees and the changelog, with who has to compile again.

Do 1 to 3 in one change. With 1 alone, `verifyMuldiv` no longer helps to prove a `muldiv`, and `hs/t/y/verifyMuldiv.rsh` and `veriMuldiv.rsh` fail. With 2 alone, fault A remains.

`a <= UInt.max / b` cannot overflow itself. Do **not** bind the product to a variable and compare that: the verifier assumes that a variable is in the range of its type (`assertInvariants`), so the claim would prove itself.

## Relevant Files

Use these files to implement the feature:

- `hs/src/Reach/Eval/Core.hs`: `make_var_'` (from line 2645) makes the claims; `SLPrim_verifyMuldiv` (line 4459) makes the statement. The fix of A and B is here.
- `hs/src/Reach/AST/SL.hs`: `sprimToPrim`, which decides whether an operation is verified. Read only.
- `hs/src/Reach/Verify/SMT.hs`: `doClaim`, for fault C. `smtMulDiv` and `assertInvariants` do not change.
- `hs/src/Reach/EraseLogic.hs`: why fault B has no check. Read only in ticket 1.
- `hs/src/Reach/Connector/ETH_Solidity.hs`, `ALGO.hs`: `MUL_DIV`, what the contracts do. Read only in ticket 1.
- `hs/t/y/{verifyMuldiv,veriMuldiv,safeMuldiv_new_ctxt,sol_only_branch_range}.rsh`, `hs/t/n/{veriMuldiv,safeMuldiv_new_ctxt,sol_only_branch_range}.rsh`: the fixtures that use these operations. With `examples/muldiv` and `examples/pr855`, they are all the programs that do.
- `docs/src/rsh/compute/index.md` (from line 2417): `muldiv`, `veriMuldiv`, `safeMuldiv`, `verifyMuldiv`.
- `docs/src/guide/verum-guarantees/index.md`: the section on proofs from earlier compilers.
- `docs/src/guide/verified-solidity-programming/index.md` (line 150): says that `muldiv` does not avoid the bound. True once this is fixed.
- `docs/src/changelog/index.md`.
- `research/verum/assurance/regressions.json`, `regression-matrix.md`: mistakes found in the verifier that must stay corrected.
- `examples/verified-bank/`: the shape of the bank and of its Foundry test.
- `.github/workflows/ci.yml` (lines 150-180): the list of Foundry tests.

### New Files

- `hs/t/n/sol_only_muldiv_product.rsh`: `muldiv` and `veriMuldiv` on a straight line, each with the false identity.
- `hs/t/n/sol_only_muldiv_quotient_guard.rsh`: the reproducer with a hand-written bound on the quotient only.
- `hs/t/n/muldiv_product_verum.verum`: the reproducer of the report.
- `hs/t/n/sol_only_invariant_{enforce,require,verify}.rsh`, `hs/t/n/verum_invariant_enforce.verum`, and their partner `hs/t/y/sol_only_invariant_claims.rsh`: fault C.
- `hs/t/y/sol_only_muldiv_product.rsh`: the partners that are true: with `enforce`, with `verifyMuldiv`, with constants, and with `safeMuldiv`.
- `examples/muldiv-bank/`: `index.rsh`, `README.md` and `foundry-test/`, the corrected bank.
- The goldens (`.txt`) of the above, written by the suite.

## Contract

**Risk**: R3. A mistake here voids proofs about contracts that hold money. `AGENTS.md` rates `Eval/` as medium, but it asks for escalation on any change to verification soundness, and the fault is of that kind. A person has to approve the change.

**Invariants**

- I1. If a program for Ethereum verifies, no `muldiv` or `veriMuldiv` in its contract can wrap, for any arguments that reach it.
- I2. Whatever the verifier assumes from a `verifyMuldiv` in a consensus step, the contract checks, and refuses the call if it is false.
- I6. A claim in an invariant is assumed only if it was proved wherever the loop is entered or continued.
- I3. No claim is removed or weakened: the claims on the divisor and the quotient stay, and no program that is refused now becomes provable.
- I4. A program only for Algorand keeps the wide product: `muldiv` may pass `UInt.max` in between. An `export` of a module does not: it has no `connectors` option, and is held to both networks.
- I5. `safeMuldiv` does not change.

**Refusals**

- `muldiv(x, 2, 2)` and `veriMuldiv(x, 2, 2)` with an unbounded `x`: `mul overflow`, exit status not 0, no `.sol`.
- The same with only the quotient bounded: also refused.
- An invariant with an `enforce`, `require` or `verifyMuldiv` that may be false: refused.
- A publication for which `verifyMuldiv(x, 2, 1)` is false: the contract reverts before it changes any state.

**Failure behaviour**: as now. If the solver answers `unknown` or runs out of time, the claim fails and nothing is emitted. `verifyMuldiv(x, 0, z)` does not revert: the contract divides by 1 if `b` is 0. A division in a `?:` is not enough, because the optimizer moves it out if two claims share it.

**Simpler alternative rejected**

- *The fix in the report*: the claim it adds is already made, and holds in the exploit.
- *Emit `safeMul` for a verified `muldiv`*: one line, and it closes A. But `verified` arithmetic is meant to need no check, gas would change without a word, and Algorand and Ethereum would then disagree about a program that verifies. It does nothing for B.
- *Refuse `muldiv` under `--sol`*: refuses correct programs, and leaves the same fault with `verifyArithmetic`.
- *Model the wrap in SMT* (`mod 2^256`): the most literal, but it makes every query with `muldiv` harder for the solver, and the author learns of the overflow only if some other claim fails.
- *Claim the product for every connector*: no condition on Ethereum, but it takes wide arithmetic from Algorand, which is what `muldiv` is for.

## Implementation Plan

### Phase 1: Foundation
Write the false programs as tests first, and see that each verifies with the compiler as it is.

### Phase 2: Core Implementation
One helper for the condition, used by the operation and by the statement. Both are in `Eval/Core.hs`.

### Phase 3: Integration
Fixtures, the Foundry test, the regression matrix, the documents. Then remove the constructor that is no longer made.

## Step by Step Tasks

### 1. Write the failing tests
- Add the new files in `hs/t/n` and `hs/t/y`, and `examples/muldiv-bank`.
- Compile each program in `hs/t/n` with the present compiler, and record that it **verifies**. A test that is refused already shows nothing.

### 2. Claim the product
- In `make_var_'`, let `verifyMul` take `a` and `b` instead of taking them from `dargs`.
- For `MUL_DIV pv`, after `chkDiv`, call it with the first two arguments if `"ETH"` is a key of `dlo_connectors`. Take the name from the connector, not from a literal, if that adds no import cycle.
- Leave `chkMul` as it is. For Algorand it is the claim that matters.
- A comment should say why Ethereum differs, and why the product is not bound to a variable.

### 3. Make `verifyMuldiv` a claim that is kept
- Replace the `DLE_VerifyMuldiv` that `SLPrim_verifyMuldiv` makes by `doClaim cl ca (Just "muldiv overflow")`.
- For Ethereum, `ca` is the condition of step 2. For only Algorand, it is `UInt256(a) * UInt256(b) / UInt256(c) <= UInt256(UInt.max)`: that product cannot overflow, since each factor is below 2^64.
- Keep the kinds of claim: `CT_Assume` in a local step, `CT_Require` in a consensus step, `CT_Enforce` in an export, otherwise `CT_Assert`.

### 4. Correct the fixtures
- `hs/t/y/safeMuldiv_new_ctxt.rsh` relies on fault A. Add `enforce(y == 0 || x <= UInt.max / y)` before its `muldiv`. Do not move it to `hs/t/n`.
- `hs/t/y/verifyMuldiv.rsh` and `veriMuldiv.rsh` need no change to verify. Their Solidity and TEAL gain checks.
- `hs/t/n/veriMuldiv.rsh` and `safeMuldiv_new_ctxt.rsh` fail for one more reason.
- Get the goldens with `scripts/check-goldens.py --propose DIR`, review each, and apply them. Never edit them by hand.

### 5. Test on an EVM
- `examples/muldiv-bank/foundry-test`: the bank with `enforce(amt <= UInt.max / 2)`. A deposit of 2^255 for 0 wei reverts, the victim can still withdraw, and for any amount an account is credited exactly what it paid.
- In the same place, the contract of fault B: publishing `x = 2^255` reverts, and `UInt.max / 2` is accepted. Also that `verifyMuldiv(x, 0, z)` does not revert.
- Add it to the Foundry tests in `ci.yml`.

### 6. Test the tests
- In a scratch build, take out step 2, then step 3, then the condition on Ethereum. After each, a test must fail. Record which.

### 7. Record and document
- `regressions.json`: an entry `muldiv-product`, with the programs in `hs/t/n` and `hs/t/y`. Run `scripts/check-verum-regressions.py --write`.
- `docs/src/rsh/compute/index.md`: `muldiv` says what must fit on each connector; `veriMuldiv` says what is claimed; `verifyMuldiv` is no longer "required", and says that a `require` is checked by the contract. Update the `md5` of any fixture that is loaded and changed.
- `verum-guarantees`: add this to the proofs that could be false, with the bank.
- Changelog, under **Security**: compile and deploy again if a program for Ethereum uses `veriMuldiv`, or `muldiv` with verified arithmetic (always the case with `reach sol` and Verum), or relies on `verifyMuldiv` in a consensus step, on either network. Deployed contracts keep the problem.

### 8. Remove `DLE_VerifyMuldiv` (separate PR)
- Nothing makes it after step 3. Remove it from `AST/DLBase.hs`, the passes, `Verify/`, `Backend/JS.hs`, `Simulator/Core.hs` and both connectors.
- No golden may change.

### 9. Validate
- Run the `Validation Commands`, and get a review from someone who did not write the change.

## Testing Strategy

### Unit Tests
The goldens in `hs/t`. There are no smaller tests of `Eval/Core.hs`, and this does not need any.

### Integration Tests
- Foundry, step 5.
- `algo-data-digest` and the other tests on an Algorand node must not change. An Algorand-only program with a `muldiv` that needs the wide product must compile, and `verifyMuldiv` in it must be in the TEAL.

### Negative Cases

| Contract | Try | Must see |
|---|---|---|
| I1 | `muldiv(x, 2, 2)`, `veriMuldiv(x, 2, 2)`, `x` unbounded | `mul overflow`, no `.sol` |
| I1 | the same with `verifyArithmetic`, for `[ETH, ALGO]`, without `--sol` | `mul overflow` |
| I1 | only the quotient bounded by hand | `mul overflow` |
| I1 | the bank with no bound | `mul overflow` |
| I2 | publish `x = 2^255` to the contract of fault B | reverts |
| I3 | `hs/t/n/veriMuldiv.rsh` | still fails `div by zero` |
| I4 | Algorand only, `x` and `y` near `UInt.max`, `z` at least `y` | verifies |
| I5 | `safeMuldiv(x, 2, 2)` | verifies, and the contract has `safeMul` |

### Edge Cases
- `b` is 0, constant or not; `c` is 0 (`div by zero`, as now).
- The largest `x` that is allowed, and one more.
- `muldiv(x, y, 1)`, `muldiv(1, y, z)` and `muldiv(x, y, y)`, which the optimizer rewrites after the claims are made.
- `muldiv` in a branch that checks its bound (`sol_only_branch_range.rsh` verifies in the prototype), in an invariant, in a view and in a local step.
- A `muldiv` of constants, which is computed when compiling.

## Acceptance Criteria

1. Each program in `hs/t/n` from step 1 verifies with the compiler before this change, and is refused after it with `mul overflow` and no `.sol`.
2. Each partner in `hs/t/y` verifies, and is emitted.
3. A false `verifyMuldiv` in a consensus step reverts on an EVM. The `.sol` of the example of fault B has the check, and so does the TEAL of an Algorand-only program.
4. An Algorand-only program whose product passes `UInt.max`, but whose quotient fits, verifies.
5. In Foundry, 2^255 shares for 0 wei are refused by the corrected bank, and every accepted deposit credits what it paid.
6. With step 2, step 3 or the condition on Ethereum taken out, at least one test fails.
7. The whole suite passes. The only goldens that differ belong to programs that use `muldiv`, `veriMuldiv` or `verifyMuldiv`.
8. The reference, the guarantees and the changelog say what changed and who must compile again. No sentence says that a bound on the quotient is enough on Ethereum.
9. `DLE_VerifyMuldiv` is not in `hs/src`, and removing it changes no golden.

## Validation Commands
Execute every command to validate the feature works correctly with zero regressions.

- `cd hs && make expand && make hs-build`
- `scripts/check-goldens.py muldiv Muldiv branch_range` for the fixtures (needs Docker)
- `scripts/check-goldens.py` for the whole suite
- `scripts/check-verum-regressions.py`
- `scripts/check-verified-examples.sh`
- `scripts/check-verum-playground.sh`
- `scripts/check-verum-differential.sh`
- `REACH_DOCKER=0 ./reach sol examples/muldiv-bank/index.rsh && examples/muldiv-bank/foundry-test/run.sh`
- `examples/verified-solidity/foundry-test/run.sh`, after `reach sol` on that example
- `scripts/build-ormolu.sh`, then the pre-push hook, for the format
- `make sh-lint`
- `! grep -rn DLE_VerifyMuldiv hs/src` (ticket 3 only)

## Work Breakdown

**Complexity**: M — 9 steps; about ten new files, nearly all of them tests; two areas, the compiler and the documents, with CI; no migration and no external integration. The change to the compiler itself is about 80 lines in two files.
**Recommended tickets**: 3
**Project**: Sound `muldiv` on Ethereum

| # | Title | Type | Scope | Domain | Priority | Depends On | AC |
|---|---|---|---|---|---|---|---|
| 1 | Claim that the product of `muldiv` fits, and enforce `verifyMuldiv` | bug | Steps 1-4, 6, 7, 9: the fix, its goldens, the regression entry and the disclosure | backend | 1 | — | 1, 2, 3 (the emitted checks), 4, 6, 7, 8 |
| 2 | Test the `muldiv` bank and `verifyMuldiv` on an EVM in CI | chore | Step 5: `examples/muldiv-bank` and its Foundry test | solidity | 2 | 1 | 3 (the reverts), 5 |
| 3 | Remove the unused `DLE_VerifyMuldiv` | chore | Step 8: no change of behaviour | backend | 4 | 1 | 9 |

Run the Foundry tests of ticket 2 before ticket 1 merges, even if they are reviewed later. They are the evidence for I1 and I2.

## Notes

### Decisions needed

1. **Does 0.1.15 wait for this?** Yes, decided on 2026-12-26. Its PR (#166) is merged, and it is not tagged until this is merged too. The entries are under 0.1.15, and `VERSION` does not change.
2. **How to disclose it.** I recommend what was done for #120: the changelog and the guarantees page, in the PR of the fix.
3. **A stricter `verifyMuldiv` on Ethereum.** Some correct programs with `verifyArithmetic` will need a bound such as `check(b == 0 || a <= UInt.max / b)`. I see no way to avoid that: their contracts could wrap.

### Not verified

- The check of `verifyMuldiv` in `UInt256` adds to the size and cost of Algorand programs. I have not measured how much.
- I have not checked whether Reach upstream has the same faults.

### What the implementation showed

- Each part was taken out in a scratch build. Without the claim on the product, the three false programs and `muldiv_product_both.rsh` verify. With the old `verifyMuldiv`, `hs/t/y/sol_only_muldiv_product.rsh` and `examples/muldiv-bank` fail. Without the exception for Algorand, only `hs/t/y/muldiv_wide_algo.rsh` fails.
- Fault B on a private Algorand node, with a program whose second publication is `verifyMuldiv(x, y, z)`: the contract from before accepts products whose quotient does not fit. Now it refuses them, and accepts `UInt.max * UInt.max / UInt.max`. No test in CI does this.
- An independent review found fault C, and that two `verifyMuldiv` with the same `b` reverted if `b` is 0. Both were corrected after it, with tests that fail without the corrections.
- A second review of those corrections found no false claim that is proved. It found correct programs that are now refused: a `require` or `verifyMuldiv` of a loop variable in an invariant, unless a bound comes before it, and an `enforce` about the element in `Map.all`. The changelog says so.
- On Algorand, `verifyMuldiv(x, y, 0)` is refused, by the division.

### Other

- No new library.
- `UInt` has at most 256 bits on both connectors. If a connector is added, whether it has a wide product must be asked of it. With two, a name is enough.
- On Ethereum, a full 512-bit `mulDiv`, as in OpenZeppelin, would let `muldiv` pass `UInt.max` as on Algorand. That is a feature and not this fix.
