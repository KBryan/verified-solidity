# algo-mul-div

A regression test for the optimizer of the TEAL.

A rule removed `*`, `int k`, `/` and `int k`, which is `x * y / k` followed by the same constant (#230).
`x * y / 8 % 8` became `x % y`, so `rem` returned 40 for 100 and 60, although `r < 8` was proved.

The test deploys the contract to a private Algorand node, and compares what each API returns with the same arithmetic in Python.

## Run

```
make run
```

This needs Docker for the node, and Algorand's `goal` on `PATH` to compile: [`scripts/goal-devnet`](../../scripts/goal-devnet) can be that.
