# algo-shifts

A regression test for `<<` and `>>` on Algorand.

They were written to the TEAL as `<<` and `>>`, which are not opcodes, so the compiler stopped (#227).
`shl` and `shr` alone are not enough: they fail if the amount is 64 or more, and they do not take a `UInt256`.

The test deploys the contract to a private Algorand node, and compares what each API returns with the same shifts in Python.

## Run

```
make run
```

This needs Docker for the node, and Algorand's `goal` on `PATH` to compile: [`scripts/goal-devnet`](../../scripts/goal-devnet) can be that.
