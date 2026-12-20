# verified-fee-splitter

Forwards each payment to its recipient, less a fee in basis points that goes to the Owner.
It is the arithmetic example of the [programming guide](../../docs/src/guide/verified-solidity-programming/index.md).

`Payer_pay(to, amount)`: pay `amount`; `to` receives it less the fee. Returns the fee.

## Compile

```sh
REACH_DOCKER=0 ../../reach sol index.rsh
```

## What is proved

+ The contract holds no funds between calls: each payment is split in full.
+ The fee never exceeds the payment, for any rate up to 100%.
+ No arithmetic overflows: `pay` rejects amounts over `UInt.max / 10000`, because the fee multiplies before it divides.

## What is not proved

+ **Who receives which part.** Swapping the two recipients would still verify.
+ **That either transfer succeeds.** Ether is sent with Solidity's `transfer`, which forwards 2300 gas. An Owner that cannot receive ether with it makes every payment with a fee fail.
