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

This checks 218 theorems and writes `build/index.main.sol`, `build/index.main.abi.json` and `build/index.main.verify.json`.

## What is proved

+ The contract's balance always equals the amount raised (minus refunds paid), and is zero at exit.
+ Every payout and refund is covered by the contract's balance.
+ The pledges add up to the amount raised while they are collected, and to what is left while they are refunded.
+ No arithmetic overflows. No pledge exceeds the sum, so a backer's running pledge cannot overflow and a refund never exceeds what is left.

## Runtime guards

+ The deadline is `thisConsensusTime() + window`. Block numbers are nowhere near 2^256, but the verifier does not know that, and when the Creator is dishonest it does not assume a published `window` fits in a `UInt` either. An `enforce` rejects the deployment if the sum would overflow.
+ A pledge must keep the total below `UInt.max`. There is far less ether than that, but the proof of the sum needs it: `Map.sum()` cannot be proved under `reach sol`, so the invariants add up with a function that stops at `UInt.max`.

## What is not proved

+ **Whose pledge is recorded, and who is refunded.** The sum is the same whoever is credited, and the balance is the same whoever is paid.
+ **Liveness of refunds.** The program ends only when every pledge is refunded. Anyone can push each refund, so one silent backer cannot block the others. But if a backer's address rejects ether (a contract without a payable `receive`), that refund always reverts: the program never reaches `exit()`, though every other backer can still be refunded.
+ **Liveness of closing.** Someone has to call `Anyone_close` after the deadline.
