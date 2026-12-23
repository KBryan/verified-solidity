The rejected line was `within absoluteTime(deadline)`. The deadline is published by the buyer and nothing bounded it. With no participants assumed honest, the verifier found `deadline = UInt.max + 1`, which makes the time-limit arithmetic underflow. The fix is a `checking` clause on the publication that sets the deadline, so the contract itself rejects such a value.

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

The interface and the payment logic are unchanged. I haven't compiled this version.

How it meets the requirements:
- **Before the deadline:** only the Buyer can publish the decision. Approving pays the seller, and declining refunds the buyer.
- **From the deadline on:** `closeTo` sends the balance back to the Buyer. A transaction still has to trigger this, and since Buyer is the only participant, the buyer is the one who sends it. The refund does not happen automatically.
- **Nothing left over:** both paths pay out the deposit before the program ends.