# array-read-in-branch

A regression test for the optimizer, on Ethereum and Algorand.
Where a condition guards the read or write of an array, as in `i < 3 ? a[i] : 7`, the contract must check the condition first.
Before the fix (#205), it could read the array first, and so refuse a call with an index outside of the array instead of using the other value.

## Run

```
make run
```

`foundry-test/run.sh` deploys the emitted Solidity under Foundry's `forge`, and is skipped when `forge` is not installed.
`algod-test/run.py` deploys the contract to a private Algorand node.
It needs Docker, and Algorand's `goal` on `PATH` to compile: [`scripts/goal-devnet`](../../scripts/goal-devnet) can be that.
