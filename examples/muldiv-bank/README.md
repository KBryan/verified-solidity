# muldiv-bank

Shows that a contract does what was proved about `muldiv`, also for amounts whose product would overflow.

| Program | What it does |
|---|---|
| `main` | a bank in which a share costs `muldiv(shares, 2, 2)` |
| `guard` | bounds a `muldiv` with `verifyMuldiv` in a consensus step |
| `safe` | leaves it to the contract to check that the divisor of a `safeMuldiv` is not zero |

On Ethereum, `muldiv(a, b, c)` has no wide product: `a * b` wraps at 2^256.
Without the bound on `shares`, 2^255 of them would cost nothing, and could be exchanged for the money of others.
The compiler refuses that program: `hs/t/n/sol_only_muldiv_product.rsh` is a shorter one with the same mistake.

Nobody has to use the frontend, so what `verifyMuldiv` requires has to be checked by the contract too.

## Compile

```sh
REACH_DOCKER=0 ../../reach sol index.rsh
```

## Test

`foundry-test/run.sh` runs the emitted contracts under Foundry's `forge` (skipped when `forge` is not installed):

```sh
./foundry-test/run.sh
```
