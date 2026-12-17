# sol-loop-aliasing

A regression test for the Solidity backend.
A loop that builds a tuple on each iteration and stores it in an array must give each iteration its own memory object; otherwise every entry holds the last tuple.

```sh
REACH_DOCKER=0 ../../reach sol index.rsh
./foundry-test/run.sh
```

`foundry-test/run.sh` deploys the emitted contract under Foundry's `forge` with `xs = [1, 2, 3]` and checks that the `ys` view is `[(1, 1), (2, 2), (3, 3)]`.
It is skipped when `forge` is not installed.
