# arbiter-escrow-verum

An escrow with three parties, written to show Verum's functional side: a data type for the decision, an exhaustive `match`, a refinement type and a pipeline.

1. The Seller deploys with a price, the arbiter's address and a deadline, a block number.
2. The Buyer pays the price.
3. Before the deadline, the Arbiter releases the payment to the Seller, refunds the Buyer, or splits it.
   After the deadline, any of the three can end it, and the Buyer gets the payment back.

## Compile and test

```sh
verumc --sol index.verum
./foundry-test/run.sh
```

The tests try the Buyer, the Seller and a stranger as the Arbiter, and each is refused.

## What to copy

- **`Arbiter.set(arbiter)`.** A participant is whichever account takes its first step.
  Without this line the program still verifies, and the Buyer could refund itself, or the Seller release the payment to itself.
  See [the guarantees](../../docs/src/guide/verum-guarantees/index.md).
- **Checks that the roles differ.** The Seller and the Buyer cannot be the Arbiter.
- **`within`.** An arbiter who never decides does not keep the payment forever.

## What is not proved

- **That the arbiter is fair.** It can give everything to either side.
- **Who the Buyer is.** Anyone can pay, and whoever pays is refunded.
- **That the Seller and the Buyer differ.** A Seller who buys only pays itself.
