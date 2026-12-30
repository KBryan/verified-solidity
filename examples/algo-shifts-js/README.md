# algo-shifts-js

A regression test for `<<` and `>>` in the JavaScript standard library, on Algorand.

The compiler wrote them as `stdlib.lsh` and `stdlib.rsh`, which did not exist, so a shift in the frontend failed with a `TypeError` (#233).
[`algo-shifts`](../algo-shifts) tests the contract alone.

The test bundles `js/stdlib` from this repository, and runs a participant against a private Algorand node.
The participant computes the shifts, the contract requires that they are equal to its own, and the test compares them with the same shifts in Python.
Then it changes each shift in the compiled JavaScript to give a wrong result, and the contract must refuse it.

The generated part of the library with the Ethereum token contracts is replaced by a stub, because this program does not use it.

## Run

```
make run
```

This needs Node.js, npm (which downloads the packages in `algod-test/package-lock.json`), Docker for the node, and Algorand's `goal` on `PATH` to compile: [`scripts/goal-devnet`](../../scripts/goal-devnet) can be that.
