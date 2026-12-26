# algo-check-remote

Shows that a contract on Algorand gets a value of the right type from a remote call, whatever the other contract returns.

Compiled with Reach from before this example was added, the contract goes on with values that the program cannot have, such as a `Bool` that acts as `true` but is not equal to it.
Now:

- A `Bool` that is not 0 is `true`. Contracts that follow Algorand's ABI return `0x80` for `true`.
- The call fails if a `Data` has a variant that does not exist, if there are too few bytes, or if nothing is returned.
- Bytes to spare are ignored.

The test deploys the contract to a private Algorand node, with another one that returns the bytes that the test chooses.

What the other contract puts in the padding of a `Data` is not checked, and neither is whether its answer is true.

## Run

```
make run
```

This needs Docker for the node, and Algorand's `goal` on `PATH` to compile: [`scripts/goal-devnet`](../../scripts/goal-devnet) can be that.
