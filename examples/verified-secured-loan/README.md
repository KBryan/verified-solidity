# verified-secured-loan

A collateralised loan, adapted from [`secured-loan`](../secured-loan/) for `reach sol`.
The Borrower deposits `collateral` of a token and asks for `principal`, in the network token, to be repaid as `repayment`.

1. Any lender may fund the loan with `Lender_fund`, paying `principal`, before the funding window closes. The principal goes straight to the Borrower.
2. The Borrower repays `repayment` with `Debtor_repay` before maturity and gets the collateral back.
3. After maturity without repayment, anyone may call `Anyone_liquidate` to hand the collateral to the lender.

If nobody funds the loan in time, anyone may call `Anyone_cancel` to return the collateral to the Borrower.
Unlike the original, the lender is whoever funds first rather than a fixed participant, and every step is a named API function.
The API for repayment is `Debtor` because `Borrower` is already the name of the deploying participant.

## Compile

```sh
REACH_DOCKER=0 ../../reach sol index.rsh
```

This checks 49 theorems and writes `build/index.main.sol`, `build/index.main.abi.json` and `build/index.main.verify.json`.

## Test

`foundry-test/run.sh` runs the emitted contract under Foundry's `forge` (skipped when `forge` is not installed):

```sh
./foundry-test/run.sh
```

It tries every path with four tokens, which return `true` or nothing, and which call the sender and the recipient or do not.
Those that are called try to use the contract again, and are refused.
It also pays the borrower and the lender through wallets that need more than 2,300 gas, and that call back.

## What is proved

+ Token linearity for the collateral token and the network token: the contract holds nothing at exit, on every path (repaid, liquidated or cancelled).
+ Every transfer is covered by the contract's balance.
+ Only the Borrower can repay.
+ No arithmetic overflows.

## Runtime guard

Both deadlines are `thisConsensusTime() + window`.
Block numbers are nowhere near 2^256, but the verifier does not know that, and when the Borrower is dishonest it does not assume a published window fits in a `UInt` either.
`deadlineAfter` enforces that the sum does not overflow, which never happens on a real chain.

## What is not proved

+ **Token behaviour.** The collateral token is an external ERC-20 contract; the proofs assume it moves balances as ERC-20 describes.
+ **Fairness of the terms.** The program requires `principal <= repayment` and nothing else. Whether the collateral is worth the loan is the lender's judgment.
+ **Liveness.** Each fallback needs someone to call `Anyone_cancel` or `Anyone_liquidate` after its deadline.
