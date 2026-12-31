# price-feed-verum

A sale whose price comes from another contract, which Verum calls directly with `remote`.

1. The Seller deploys with the address of a price feed, which cannot be changed.
2. Anyone calls `Buyer.buy(most)` and pays `most`, the highest price that they accept.
3. The contract asks the feed for the price, pays it to the Seller, and gives the buyer the rest back.

## Compile and test

```sh
REACH_DOCKER=0 ../../reach sol index.verum
./foundry-test/run.sh
```

`rejected-trusts-the-feed.verum` uses the answer without checking it.
The compiler refuses it, because the price could be more than the buyer paid.

## What to copy

- **`remote(address, Interface)`** needs no `.rsh` module, so the program also compiles with `--verum-only`.
- **`enforce` on the answer.** The verifier takes the answer to be any number.
  After the `enforce`, it can prove that the payment is covered.
- **The buyer's limit.** Without it, a feed could take more than the buyer expected.

## What is not proved

- **That the price is right.** The feed is trusted, and `vr_assumptions` in `build/index.main.verify.json` lists the call.
  A feed that answers 0 gives the item away.
- **That a sale can happen.** If the feed reverts, has no code or asks too much, the step reverts and the buyer keeps their ether.
  The feed cannot be replaced, so if it is broken for good, nobody can ever buy.
- **That the feed cannot call back.** The contract refuses this when it runs, and a test tries it.
  The feed can read the contract's views during the call.
