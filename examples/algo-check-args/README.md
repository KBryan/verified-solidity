# algo-check-args

Shows that a contract on Algorand refuses arguments that do not encode a value of their type.

The frontend never sends any, but somebody who calls the contract directly can.
Compiled with Reach from before this example was added, the contract accepts them, and goes on with values that the program cannot have:

- A `Bool` that is neither 0 nor 1 acts as `true`, but is not equal to it.
- What is left over from an argument that is too long becomes the start of the next one.

The test deploys the contract to a private Algorand node, and calls it with valid arguments and with others.
It calls the methods of the APIs and of a view, and the one that takes all publications of a step.

The padding of a `Data` is not checked.

## Run

```
make run
```

This needs Docker for the node, and Algorand's `goal` on `PATH` to compile: [`scripts/goal-devnet`](../../scripts/goal-devnet) can be that.
