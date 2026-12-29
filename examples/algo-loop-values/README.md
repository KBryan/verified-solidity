# algo-loop-values

A regression test for how variables get scratch slots on Algorand.

`Array.map` and `Array.reduce` run their body once for each element.
A value from outside of the loop is read in every iteration, so it must keep its slot until the loop ends.
Before the fix (#225), the slot was free after the last use in the body, and a variable that the body defined later could take it.
The next iteration then read the wrong value.
The program still verified, because the proof is about the program and not about the TEAL: here, `reduced` returned 9000011 for 9, although `r < 13` was proved.

The program is written in Verum, which is lowered to Reach, so `.rsh` programs had the same problem.

The test deploys the contract to a private Algorand node, and compares what each API returns with the same loops in Python.

## Run

```
make run
```

This needs Docker for the node, and Algorand's `goal` on `PATH` to compile: [`scripts/goal-devnet`](../../scripts/goal-devnet) can be that.
