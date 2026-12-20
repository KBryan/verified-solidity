# verified-escrow-deadline

`../verified-escrow` with a deadline, so that a silent buyer cannot lock the funds.
It is the first worked example of the [programming guide](../../docs/src/guide/verified-solidity-programming/index.md).

1. The Seller deploys with a `price` and a `window` in seconds.
2. A buyer calls `Buyer_deposit`, paying exactly `price`. It returns the deadline.
3. Before the deadline, the buyer calls `Buyer_release` to pay the Seller.
4. From the deadline on, anyone calls `Anyone_refund` to return the deposit to the buyer.

## Compile and test

```sh
REACH_DOCKER=0 ../../reach sol index.rsh
./foundry-test/run.sh
```

## What is proved

+ The deposit is paid out exactly once, and the contract ends with a zero balance.
+ Only the buyer can release the funds (the `assert` in the release branch).
+ Computing the deadline cannot overflow.

## Runtime guard

The deadline is `thisConsensusSecs() + window`.
Block times are nowhere near 2^256, but the verifier does not know that, so an `enforce` rejects a deposit whose deadline would overflow.

## What is not proved

+ **Who is paid.** The verifier checks that all the money leaves, not that it goes to the right party. `foundry-test/` checks the payees.
+ **That a refund succeeds.** Ether is sent with Solidity's `transfer`, which forwards 2300 gas. If the buyer is a contract whose `receive` needs more, the refund always reverts.
+ **That the buyer is treated well.** There is no dispute step: a buyer who never releases gets the money back, even if the Seller delivered.
