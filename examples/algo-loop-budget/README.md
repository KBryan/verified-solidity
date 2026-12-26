# algo-loop-budget

Shows that a contract on Algorand gets enough budget for a loop that calls a subroutine.

A call on Algorand can use 700 units of budget.
When a step needs more, the compiler has it call a companion contract, as many times as needed, and each call adds 700.
The compiler finds that number from an estimate of the cost.

Compiled with Reach from before this example was added, a subroutine that is called in a loop counts only once in the estimate.
The contract then gets too little budget, and refuses every call to `five`, `long` and `nested`, without a warning when it is compiled.

The test deploys the contract to a private Algorand node, and calls each API with the budget that the compiler says it needs.

## Run

```
make run
```

This needs Docker for the node, and Algorand's `goal` on `PATH` to compile: [`scripts/goal-devnet`](../../scripts/goal-devnet) can be that.
