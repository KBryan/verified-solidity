# Evidence: a `muldiv` that divides by zero

Recorded on 2027-01-02.
This is the report of one correction.
Its starting point was `main` at `cae28a6`, after 0.1.24.

## Question

Arithmetic in Verum is always verified, so a program that can divide by zero is refused.
**Is that so for every use of `muldiv(a, b, c)`?**

## Finding

It was not.
The evaluator gives some results without an operation, and then it made no claim about the divisor.

| Use | Result it gave | Released 0.1.24 | Now | The same with `*` and `/`, in 0.1.24 |
|---|---|---|---|---|
| `muldiv(a, b, a)` | `b` | verifies | refused, `div by zero` | refused, `div by zero` |
| `muldiv(b, a, a)` | `b` | verifies | refused, `div by zero` | |
| `muldiv(0, b, a)`, `muldiv(b, 0, a)` | `0` | verifies | refused, `div by zero` | `0 / a` is refused |
| `muldiv(0, 7, 0)` | `0` | verifies | refused, `div by zero` | `7 / 0` is refused |
| `muldiv(2^255, 4, 1) > 5` | `true` | verifies | refused, `mul overflow` | refused, `mul overflow` |
| `muldiv(a, a == b, a)` | a `Bool` | verifies | refused, a type error | |
| `safeMuldiv(a, b, a)` | `b` | no check in the contract | the contract reverts for `a = 0` | |

It was the same for `UInt256`.
No false claim was proved: a claim was missing.
What is wrong is the statement that [nothing is divided by zero](../../../../docs/src/guide/verum-guarantees/index.md), which is made of every verified program.

## Why it matters

In [`verum_muldiv_pot.verum`](../../../../hs/t/n/verum_muldiv_pot.verum), whoever calls `takeAll` gets `worth(supply, pot, supply)`, what all shares are worth.
With no shares there is no such value, and Solidity's `supply * pot / supply` reverts.
The contract of 0.1.24 paid the whole pot.

[`Pot.t.sol`](Pot.t.sol) shows that on a local EVM, with the Solidity that 0.1.24 emitted after `Checked 63 theorems; No failures!`:

```text
[FAIL: a stranger with no shares took the pot] test_stranger_without_shares_takes_nothing()
```

There is nothing to run it on now, because the program is refused.

## The rule

**A `muldiv` is accepted only if its divisor is proved not to be zero, and a `safeMuldiv` reverts if it is.**

- `evalPrimOp` in `hs/src/Reach/Eval/Core.hs` still gives the result without an operation, but first claims `c > 0`, unless `c` is a number of the program other than 0.
  Where arithmetic is not verified, and for `safeMuldiv`, that is an `enforce`, which the contract checks.
- `hs/src/Reach/Optimize.hs` made the same simplifications later. It no longer makes them for an operation that the contract has to check.
- The product is not claimed to fit where the result needs no product, as before. So a correct program needs no new bound but that on the divisor.

## To repeat it

With `verumc` 0.1.24 from the releases:

```bash
verumc --sol --no-smt-cache -o out hs/t/n/verum_muldiv_pot.verum   # exit 0
mkdir -p pot/src pot/test
cp out/verum_muldiv_pot.main.sol pot/src/Pot.sol
cp research/verum/evidence/muldiv-divisor/Pot.t.sol pot/test/
cd pot && forge test --isolate --via-ir --optimize                  # fails, as above
```

With this version:

```bash
scripts/check-verum-regressions.py muldiv-divisor
(cd examples/muldiv-bank && verumc --sol index.rsh && ./foundry-test/run.sh)
```

## What was not broken by it

A reviewer, a language model that had not written the change and was asked to break it, found two correct programs that an earlier version did:

- `muldiv(x, y, x)` with `UInt256` was a type error. [`verum_muldiv_divisor.verum`](../../../../hs/t/y/verum_muldiv_divisor.verum) has it now.
- Where the contract makes the check, the product was computed again. On Ethereum it could overflow, and on Algorand there is none for `UInt256`. [`muldiv_divisor_algo.rsh`](../../../../hs/t/y/muldiv_divisor_algo.rsh) and `testFuzz_safe_divisor` in [`muldiv-bank`](../../../../examples/muldiv-bank/README.md) have these.

## Limits

- **The cases were found by reading `evalPrimOp`**, and not by a search. `+`, `-`, `*`, `/`, `%`, `sqrt` and `pow` were tried with 0, 1 and equal arguments, and each made the claim that it should.
- The random programs of [the false claims](../false-claims/README.md) and of [the correspondence](../correspondence/README.md) have no `muldiv`, and the reference interpreter does not support it. So nothing would find the next mistake of this kind.
- **On Algorand, nothing claims that the quotient of a `muldiv` fits.** The reference says that something does, but the claim is about a variable that is assumed to be in range, so it always holds: a comment in `evalPrimOp` says so. `muldiv(x, y, z)` with only `z > 0` verifies. The contract aborts if the quotient does not fit, so no wrong number comes of it.
- No contract was deployed to a network.
