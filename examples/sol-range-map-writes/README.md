# sol-range-map-writes

A loop over `Array.range` whose body only writes to a map and emits events compiles to a loop in the contract, instead of one copy of the body for every element.
The verification engine still checks every iteration.

`fill(base)` sets `m[i]` to `base + i` and emits `wrote(i, base + i)` for every even `i` below 6.

## Compile

```sh
REACH_DOCKER=0 ../../reach sol index.rsh
```

## Test

`foundry-test/run.sh` deploys the emitted contract under Foundry's `forge` (skipped when `forge` is not installed) and checks that, after `fill(100)`:

- `m` holds `100 + i` at the even keys and nothing at the odd keys or past the range;
- exactly three `wrote` events were emitted, in order, with those values;
- a second `fill` overwrites the entries in place.
