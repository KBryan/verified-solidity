# Feature: Make the wide-product test of `muldiv` fail closed

## Feature Description
`hasWideProduct` in `hs/src/Reach/Eval/Core.hs` decides whether the verifier claims that the product in `muldiv(a, b, c)` fits.
It now asks whether every connector is known to have a wide product, and no longer whether Ethereum is absent.
A comment also says why the claims made on the result of a multiplication never fail.

## User Story
As a maintainer who adds a connector
I want the verifier to claim the product unless the connector is known to have a wide one
So that a connector nobody thought about cannot make a `muldiv` that wraps verify

## Problem Statement
`M.notMember "ETH"` takes any connector other than Ethereum to have a wide product.
With the two connectors of today that is right.
A third one with a wrapping product would silently lose the claim, which is the fault that #172 fixed for Ethereum.
The claims made after the result variable exists also look like the real check, and are not.

## Solution Statement
Name the connectors that have a wide product: `all (== "ALGO") . M.keys`.
Document both places.

## Relevant Files
- `hs/src/Reach/Eval/Core.hs`: `hasWideProduct`, its callers (`MUL_DIV` in `evalPrimOp`, and `muldivFits`), `productFits`, and `chkMul`.
- `hs/src/Reach/Connector/ALGO.hs`: emits `mulw` and `divw`, and names the connector `ALGO`.
- `hs/src/Reach/Verify/SMT.hs`: `assertInvariants` assumes the range of each variable.
- `specs/muldiv-product-soundness.md`: the fix that this follows.

## Contract
**Risk**: R3 — a wrong answer voids proofs about contracts that hold money. `AGENTS.md` rates `Eval/` as medium, but this decides what the verifier claims, so a person has to approve it.
**Invariants**:
- I1. If any connector of the program is not known to have a wide product, the product of `muldiv` is claimed to fit.
- I2. For each set of the connectors of today, the answer is the same as before.

**Refusals**: `muldiv(x, 2, 2)` with an unbounded `x` is refused with `mul overflow` for Ethereum, alone or with Algorand.
**Failure behaviour**: unchanged. A claim that the solver cannot prove fails, and nothing is emitted.
**Simpler alternative rejected**: no change. It is right today, but it fails open when a connector is added. A field on `Connector` would also do, but with two connectors a name is enough.

## Implementation Plan
### Phase 1: Foundation
None: the tests came with #172.

### Phase 2: Core Implementation
Change the predicate, and write the two comments.

### Phase 3: Integration
None: the callers do not change.

## Step by Step Tasks

### 1. Change the predicate and the comments
- Change `hasWideProduct` and its doc comment.
- Explain above `chkMul` that its claims never fail, where the real checks are, and that `divw` aborts on Algorand.

### 2. Run the Validation Commands
- If any golden output changes, stop and report it.

## Testing Strategy
### Unit Tests
None: there is no third connector to test with.

| Connectors | Before | After |
|---|---|---|
| ETH | not wide | not wide |
| ALGO | wide | wide |
| ETH, ALGO | not wide | not wide |
| none | wide | wide |
| any other | wide | not wide |

### Integration Tests
The golden tests for `muldiv`, and then the whole suite.

### Negative Cases
- I1: `hs/t/n/sol_only_muldiv_product.rsh` (Ethereum) and `hs/t/n/muldiv_product_both.rsh` (both) are refused. For an unknown connector, inspection only.
- I2: `hs/t/y/muldiv_wide_algo.rsh` (Algorand) still compiles, and no golden output changes.

### Edge Cases
- `connectors: []`: vacuously wide, as before. No contract is made.
- An `export` of a module has no `connectors` option, and is held to both.

## Acceptance Criteria
1. `hasWideProduct` is true only if every connector is `ALGO`. Not met if another name can make it true.
2. No golden output changes. Not met if the suite fails or a file under `hs/t` or `examples` differs.
3. The comments describe the code. Not met if a claim in them contradicts `SMT.hs` or `ALGO.hs`.

## Validation Commands
- `cd hs && make hs-format`
- `cd hs && HS_TEST_ARGS='-p muldiv' make hs-test`
- `scripts/check-goldens.py`
- `git status --short`

## Work Breakdown
**Complexity**: XS — 2 steps, no new source files, one module, no migration or integration
**Recommended tickets**: 1

| # | Title | Type | Scope | Domain | Priority | Depends On | AC |
|---|---|---|---|---|---|---|---|
| 1 | Make the wide-product test of `muldiv` fail closed | chore | Steps 1-2: the predicate and the comments | backend | 3 | — | 1, 2, 3 |

## Notes
Whoever adds a connector with a wide product has to add its name to `hasWideProduct`.
Forgetting to do so refuses correct programs, and does not accept false ones.
