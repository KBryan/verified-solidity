# verified-crowdfund

All-or-nothing crowdfunding, written for `reach sol`.
The Creator deploys with a `goal` and a funding `window` in blocks.

1. Until the deadline, anyone may pledge with `Backer_contribute(amount)`, paying `amount`. It returns the caller's total pledge.
2. After the deadline, anyone calls `Anyone_close`. It returns whether the goal was met.
3. If it was, the Creator receives everything raised and the program ends.
4. If not, `Backer_refund(backer)` pays a backer's whole pledge back to them. Anyone may call it for any backer, and the money always goes to the backer. The program ends when the last refund is paid.

The views `Campaign_goal`, `Campaign_deadline`, `Campaign_raised` and `Campaign_pledged(address)` expose the state.

## Compile

```sh
REACH_DOCKER=0 ../../reach sol index.rsh
```

This checks 48 theorems and writes `build/index.main.sol`, `build/index.main.abi.json` and `build/index.main.verify.json`.

## What is proved

+ The contract's balance always equals the amount raised (minus refunds paid), and is zero at exit.
+ Every payout and refund is covered by the contract's balance.
+ No arithmetic overflows. While pledges are collected, the invariant that no single pledge exceeds the total is what proves a backer's running pledge cannot overflow.

## Runtime guards

+ The deadline is `thisConsensusTime() + window`. Block numbers are nowhere near 2^256, but the verifier does not know that, and when the Creator is dishonest it does not assume a published `window` fits in a `UInt` either. An `enforce` rejects the deployment if the sum would overflow.
+ A refund `enforce`s that the pledge is at most what is left. The pledges always sum to what is left, so this never fails, but that is a fact about the sum of a `Map`. Under `reach sol`, an invariant using `Map.sum()` or `Map.size()` cannot be proved, because the fold's own additions are checked for overflow. So the sum is not stated, and this one comparison is checked at runtime instead.

Because the sum is not part of the proof, the verifier does not show that each backer gets back exactly what they pledged. It shows that no refund pays out more than the contract holds and that the program can only exit with a zero balance.

## What is not proved

+ **Liveness of refunds.** The program ends only when every pledge is refunded. Anyone can push each refund, so one silent backer cannot block the others. But if a backer's address rejects ether (a contract without a payable `receive`), that refund always reverts: the program never reaches `exit()`, though every other backer can still be refunded.
+ **Liveness of closing.** Someone has to call `Anyone_close` after the deadline.
