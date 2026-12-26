# sale-verum

A seller offers an item for a price, and can withdraw the offer until somebody pays.
The buyer then keeps the item, asks for a discount, or returns it.
It shows two parts of Verum that the playground does not: a race with `fork`, and a library, `terms.verum`, that other programs can import.

1. The Seller deploys with a price and two deadlines, which are block numbers.
2. Until `buyBy`, either the Seller withdraws the offer, which ends the program, or a Buyer pays the price. Whichever is first wins.
3. Until `judgeBy`, the Buyer publishes a verdict:

   | Verdict | The Seller gets | The Buyer gets back |
   |---|---|---|
   | `Keep` | the price | nothing |
   | `Discount { bps }` | the price less the discount, which is at most half | the discount |
   | `Return` | nothing | the price |

4. If a deadline passes, the Seller can end the program: with nothing if nobody bought, and with the price if the Buyer said nothing.

## Compile and test

```sh
REACH_DOCKER=0 ../../reach sol index.verum
./foundry-test/run.sh
```

## What to copy

- **`on Buyer ... then { steps }`**: the Buyer's case goes on with steps of its own and ends the program. The Seller's case does not, so the program continues after the `fork`, where nothing is left to do.
- **`within ... else` on both waits**: without the first, an offer that nobody takes stays open. Without the second, a silent Buyer locks the price.
- **Refinement types on a `pub fn`**: every program that calls `partOf` must prove that the price and the basis points are in range, and may rely on the result being at most the price.
- **`Discount { bps } if ...`**: a guard on a pattern, with a later arm for the discounts that it leaves out.

`Verdict` is declared in `index.verum`, because a type from another file cannot be used in a participant's interface.

## What is proved

- Nothing is left in the contract when it ends, on each of the paths.
- The Seller never gets more than the price, whatever the verdict.
- No arithmetic overflows.

## What is not proved

- **That the item exists, or is as described.** The contract sees only the money.
- **Who is paid.** `foundry-test/` checks each verdict, both deadlines, and that nobody else can act.
- **That the deadlines are reasonable.** The Seller chooses them. A Buyer's frontend is shown the price and `judgeBy` through `accept`, before it pays, and should refuse if there is too little time.
- **That a recipient can be paid.** `Discount` pays both in one step. If one of them is a contract that refuses ether, that step fails for both; the Seller can still end the program after `judgeBy`, if they can be paid.

This is an example, and nobody has audited it.
