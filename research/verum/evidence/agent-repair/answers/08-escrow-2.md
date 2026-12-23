The program was missing a bound on the published `deadline`. `within absoluteTime(deadline)` subtracts from the deadline, so the verifier must prove `deadline <= UInt.max`. Nothing established that for the published value, as the counterexample shows (`deadline = UInt.max + 1`). The fix is a `checking` clause on the step where the deadline is published, so the contract enforces the bound:

```verum
verum 0.1

protocol main {
  setOptions({ connectors: [ETH] })
  participant Buyer {
    seller: Address
    amount: UInt
    deadline: UInt
    approve: () -> Bool
  }

  at Buyer { let (seller, amount, deadline) = reveal((interact.seller, interact.amount, interact.deadline)) }
  Buyer publishes (seller, amount, deadline)
    checking { check(deadline <= UInt.max, "deadline is too large") }
    paying amount

  at Buyer { let approved = reveal(interact.approve()) }
  Buyer publishes approved
    within absoluteTime(deadline) else closeTo(Buyer, fn() => ()) {
    transfer amount to (if approved { seller } else { Buyer })
  }
}
```

The interface and behaviour are otherwise unchanged, and no existing proof obligation was removed or weakened.

How the program meets the requirements:
- **Deployment:** the buyer publishes the seller, amount and deadline, and pays the amount.
- **Before the deadline:** only the buyer can publish the decision. Approving pays the seller, and declining refunds the buyer.
- **From the deadline on:** `closeTo` sends the deposit back to the buyer. This isn't automatic: someone has to submit that transaction, and since `Buyer` is the only participant, it is the buyer's frontend.
- **Nothing left over:** both paths pay out the deposit before the program ends.