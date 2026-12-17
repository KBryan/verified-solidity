# sol-map-read-before-write

A regression test for the Solidity backend.
A map read whose value is used once must happen where the program reads it, not at its use after a later write to the same map.
Before the fix, `m[k] = fromSome(m[k], 25) % 1000 + 1` set the key to `Some` before reading it, so an absent key gave 1 instead of 26.

```sh
REACH_DOCKER=0 ../../reach sol index.rsh
./foundry-test/run.sh
```

`foundry-test/run.sh` deploys the emitted contract under Foundry's `forge`.
It checks that `inc` on an absent key uses the default 25, and that `swap` returns the value it replaces.
It is skipped when `forge` is not installed.
