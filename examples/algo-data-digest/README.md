# algo-data-digest

Shows that equal values of a `Data` type have equal digests on Algorand, whoever sends them.

On Algorand, a `Data` is a byte for the variant, then its value, then padding up to the size of the largest variant.
The caller chooses what is in the padding.
`digest`, `==` on such types, and the keys of a `Map` all use these bytes.
Compiled with Reach from before this example was added, that includes the padding, so a caller could make `==` false for two equal values, or miss an entry of a `Map`.

The test deploys the contract to a private Algorand node, and calls it with and without junk in the padding.
It compares each digest with that of the value as the frontend encodes it.

## Run

```
make run
```

This needs Docker for the node, and Algorand's `goal` on `PATH` to compile: [`scripts/goal-devnet`](../../scripts/goal-devnet) can be that.
