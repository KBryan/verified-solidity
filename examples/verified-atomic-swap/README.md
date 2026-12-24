# verified-atomic-swap

A two-token swap with a deadline, adapted from [`atomic-swap`](../atomic-swap/) for `reach sol`.
The Maker deposits `amtA` of `tokenA` and names a taker.
Before the deadline, the taker calls `Taker_accept`, paying `amtB` of `tokenB`, and both deposits change hands in that one transaction.
After the deadline, anyone may call `Anyone_refund` to return the Maker's deposit.

Unlike the original, the taker side and the refund are named API functions, so you can call them from ethers, viem or Foundry, and the refund does not depend on the Maker being online.

## Compile

```sh
REACH_DOCKER=0 ../../reach sol index.rsh
```

This checks 36 theorems and writes `build/index.main.sol`, `build/index.main.abi.json` and `build/index.main.verify.json`.

## Test

`foundry-test/run.sh` runs the emitted contract under Foundry's `forge` (skipped when `forge` is not installed):

```sh
./foundry-test/run.sh
```

It tries every path with four tokens, which return `true` or nothing, and which call the sender and the recipient or do not.
Those that are called try to use the contract again, and are refused.

## What is proved

+ Token linearity for both tokens and the network token: nothing is created or lost, and the contract holds nothing at exit.
+ Every transfer is covered by the contract's balance.
+ Only the named taker can accept.
+ No arithmetic overflows.

## Runtime guard

The deadline is `thisConsensusTime() + window`.
Block numbers are nowhere near 2^256, but the verifier does not know that, and when the Maker is dishonest it does not assume a published `window` fits in a `UInt` either.
The `enforce` before the addition aborts the deposit if the sum would overflow, which never happens on a real chain.

## What is not proved

+ **Token behaviour.** `vr_assumptions` lists the payment of each token. `tokenA` and `tokenB` are external ERC-20 contracts. The proofs assume they move balances as ERC-20 describes; a fee-on-transfer or rebasing token, or one that lies, breaks that assumption.
+ **Liveness.** If the taker never accepts, the Maker waits until the deadline for the refund. Someone has to call `Anyone_refund`; the contract never acts on its own.
