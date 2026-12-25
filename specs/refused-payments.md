# Comparison: a recipient that refuses to be paid

Status on 2026-12-24: **a comparison, not a plan**. Nothing here is implemented, or asks to be now.
It goes with [`pay-contract-wallets.md`](pay-contract-wallets.md), which lets more wallets be paid but does not help when one always refuses.

## The problem

If one payment fails, the step reverts, and nobody in it is paid.
The verifier proves that the money is there, not that it can leave.
Four tests in `examples/verum/foundry-test/test/Liveness.t.sol` show what this costs:

| Program | What a recipient that refuses can do |
|---|---|
| 06, rock-paper-scissors | In a draw, lock both stakes forever |
| 09, auction | As the seller, stop every bid |
| 12, agent coordination | Stop the other worker from being paid |
| `merchant-treasury` | As the merchant, lock the treasury |

In the first and third it hurts someone else.

## The two choices

**A. Revert**, as now. Either everyone is paid or nothing happened.

**B. Record.** If a payment fails, the contract adds the amount to what it owes that account, and goes on. The account collects it later, with a function that every such contract gets.

I prototyped B by editing emitted Solidity by hand. An account that failed to receive 1 wei collected it later.

| | A. Revert | B. Record |
|---|---|---|
| One recipient blocks others | yes | no |
| The step means what it says | yes: "paid" is paid | no: "paid" may be "owed" |
| Money an account can never accept | stays in the program, which may have another way out | is owed to that account forever |
| The contract is empty at the end | yes, except for ether forced in | **no**: it holds what is owed |
| Functions and storage | none | one function, one `Map`, for every contract that pays |
| Someone else can turn a payment into a debt | no | **yes, for some recipients** |

## What B does to the proof

The verifier proves that `balance()` is 0 at the end.
It would still prove that, because it counts a payment as made when the program makes it.
But the claim would mean less:

- Today: *the contract has paid out everything it recorded.*
- With B: *the contract has paid out, or owes, everything it recorded.*

The contract would need a second claim, that it always holds at least the sum of what it owes.
That is a sum over a `Map`, which the verifier cannot do. It would rest on the generated code and its tests, not on a proof.
`verify.json` would have to say so.

Three other parts would change:

- **After the end.** The collecting function must work after the program has ended, when every other function refuses.
- **`getUntrackedFunds()`** returns what the contract holds beyond `balance()`. It would have to leave out what is owed, or the program could pay it to someone else.
- **The lock.** Collecting is one more entry point, and must hold it.

## What B lets others do

Whoever runs a step chooses its gas limit.
With B, they can choose one that is too small for a recipient but enough to finish the step, so that a payment which would have worked is only recorded.

| Recipient, in the prototype | Result |
|---|---|
| checks that it has at least 200,000 gas | recorded, at limits from 100,000 to 230,000 |
| uses 1,000,000 or 3,000,000 gas | never: too little is left to finish the step |
| uses 6,000,000 or 12,000,000 gas | recorded, at some limits |

The money is not lost, but a recipient that is a program, and does not know how to collect, may never get it.
To prevent this the contract would have to promise each recipient a fixed amount of gas, and refuse to run with less.
That number would then be part of what every contract guarantees.

## Tokens and Algorand

- **Tokens** fail in the same way, for example when the issuer has blocked an account. B would need an amount for each token and account.
- **Algorand**: a payment runs no code, but it can fail, for example when the account has not opted in to an asset or would be left below its minimum balance. B would need a box or local state for each debt, and someone to pay for it. A program that behaves differently on the two chains is worse than either choice.

## What a program can do today

Let each recipient collect their own money in their own step.
Then whoever refuses blocks only themselves, and it is all proved.
This verifies (18 theorems), and settles a draw between two players:

```reach
const [p, o] = parallelReduce([true, true])
  .invariant(balance() == (p ? 10 : 0) + (o ? 10 : 0))
  .while(p || o)
  .api_(A.collect, () => {
    check((this == P && p) || (this == other && o));
    return [0, (r) => {
      transfer(10).to(this);
      r(null);
      return (this == P && p) ? [false, o] : [p, false];
    }];
  });
```

The program does not end until both have collected, so it says openly that money is still owed.
It costs each recipient a transaction.
For a number of recipients that is not known in advance, it needs the sum over a `Map` again. Item 6 of the plan, the vault, will show how far that can be proved.

## Recommendation

**Keep A**, for these reasons:

1. B weakens a claim that every program gets today, that nothing is left at the end, and moves part of it from the proof to the tests.
2. B changes what `transfer` means for every program, including those that rely on "all or nothing", such as a swap.
3. The pattern above gives most of the benefit where it matters, and is proved.

Before considering B again:

- **Document the pattern** in the guide, and say when to use it. This could go with item 5, whose warning is about money that can get stuck.
- **Finish item 6.** If the sum of a `Map` can be proved, B could be proved too, or written as a library.
- If B is still wanted, make it a **separate statement**, not a change to `transfer`, so that a program says where it accepts a debt in place of a payment.
