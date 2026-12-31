# spending-limit-verum

A treasury from which one account may spend, up to a limit in each period.

1. The Owner deploys with a spender, a limit and a period, which is a number of blocks. None of them can be changed.
2. Anyone calls `Funder.fund` to pay in.
3. The spender calls `Spender.spend` to pay any address.
   The first payment begins a period; when it has ended, the next payment begins another.
4. The Owner calls `Control.close`, which pays them what is left and ends the program.

## Compile and test

```sh
REACH_DOCKER=0 ../../reach sol index.verum
./foundry-test/run.sh
```

`rejected-counts-one-payment.verum` compares each payment with the limit, and not the sum of the period.
The compiler refuses it.

## What to copy

- **`allowing this == spender`**: the right to spend is an address in the state of the program, and not a participant.
- **`invariant spent <= limit`**: without it, the compiler cannot prove that `limit - before` does not wrap around.
- **`enforce(now <= UInt.max - period, ...)`**: the end of a period is a sum, which must be proved not to overflow.

## What is proved

- The contract holds what `treasury` says, never pays more than that, and holds nothing when it ends.
- The sum that it records for a period never exceeds the limit.
- No arithmetic overflows.

## Tests

`index.test.verum` has tests in Verum. Run them with `verumc --test index.test.verum`, which needs Foundry.
Two of them run on random values.
`foundry-test/` has tests in Solidity, with long random sequences of payments.

## What is not proved

- **That the record is right**: that a period is as long as it should be, and that each payment is counted.
  `foundry-test/` compares the contract with a list of all payments, in random sequences.
- **That two periods are far apart.** A period ends at a block, so twice the limit can leave within two blocks, around its end.
- **That the spender is honest.** Whoever has their key can take the limit in each period, until the Owner closes the treasury.
- **That somebody is there.** If both the Owner and the spender lose their keys, the money stays.

This is an example, and nobody has audited it.
