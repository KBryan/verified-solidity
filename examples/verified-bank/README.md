# verified-bank

A shared pool of ether with one balance per account.
It is the loop and `Map` example of the [programming guide](../../docs/src/guide/verified-solidity-programming/index.md).

+ `Saver_deposit(amount)`: pay `amount` into the caller's account. Returns the new account balance.
+ `Saver_withdraw(amount)`: take `amount` out of the caller's account. Returns the new account balance.
+ `Bank_total()` and `Bank_savedBy(address)` expose the state.

## Compile and test

```sh
REACH_DOCKER=0 ../../reach sol index.rsh
./foundry-test/run.sh
```

## What is proved

+ The contract's balance always equals `total`.
+ Every withdrawal is covered by the contract's balance.
+ No arithmetic overflows or underflows, so a withdrawal never exceeds the caller's account.

## Runtime guards

The accounts always sum to `total`, but `Map.sum` cannot be proved under `reach sol`, and this example does not use the form that can ([level 13](../verum/13-token-vault/index.verum) of the Verum playground does).
Two `enforce`s state what follows from it, and never fail:

| API | Guard |
|---|---|
| `deposit` | the caller's new account balance fits in a `UInt` |
| `withdraw` | the withdrawal is at most `total` |

## What is not proved

+ **That the accounts sum to `total`.** If `withdraw` forgot to debit the caller's account, the program would still verify, and one saver could empty the bank. `foundry-test/` checks the accounts.
+ **That a saver can be paid.** A saver whose account is a contract that refuses ether cannot withdraw, and blocks only themselves. `foundry-test/` checks this, and that a saver who calls back while being paid gains nothing.
