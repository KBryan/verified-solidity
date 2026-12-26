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
+ The accounts add up to `total`, so a withdrawal that is not debited does not verify.
+ Every withdrawal is covered by the contract's balance.
+ No arithmetic overflows or underflows, so a withdrawal never exceeds the caller's account.

## Runtime guards

| API | Guard | Why |
|---|---|---|
| `deposit` | the amount is above 0 | an empty deposit is a mistake |
| `deposit` | the new total stays below `UInt.max` | the proof of the sum needs it; there is far less ether than that |
| `withdraw` | the caller's account has the amount | without it, anyone could take the money of others |

`Map.sum` cannot be proved under `reach sol`, because its additions might overflow.
So the invariant adds up with a function that stops at `UInt.max`, and another invariant keeps the total below that.
Neither is in the contract.
An earlier version had two `enforce`s in their place, which stated less and cost gas.
[Level 13](../verum/13-token-vault/index.verum) of the Verum playground does the same for an ERC-20 token.

## What is not proved

+ **Whose account changes, and who is paid.** The sum is the same whoever is credited. If `withdraw` paid the Deployer, the program would still verify. `foundry-test/` checks this.
+ **That a saver can be paid.** A saver whose account is a contract that refuses ether cannot withdraw, and blocks only themselves. `foundry-test/` checks this, and that a saver who calls back while being paid gains nothing.
