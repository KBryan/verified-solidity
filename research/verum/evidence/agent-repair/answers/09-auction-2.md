The error comes from the published `deadline`. The verifier doesn't assume that a published value fits in the network's word, so it can't rule out `deadline > UInt.max`, and the `absoluteTime(deadline)` computation could then underflow. The fix is to check the bound where the value is received. I have not compiled this version yet.

```verum
verum 0.1

protocol main {
  setOptions({ connectors: [ETH] })
  participant Seller { reserve: UInt, deadline: UInt }
  api Bidder { bid: (UInt) -> () }

  at Seller { let (reserve, deadline) = reveal((interact.reserve, interact.deadline)) }
  Seller publishes (reserve, deadline)
    checking { check(deadline <= UInt.max, "deadline is out of range") } {

    reduce (leader = Seller, highest = reserve, held = 0, open = true)
      invariant balance() == held, "the contract holds the highest bid"
      while open {
        on api Bidder.bid(amount)
          checking { check(amount > highest, "bid more than the highest bid") }
          paying amount
          as k {
          transfer held to leader
          k(())
          next (this, amount, amount, true)
        }
        within absoluteTime(deadline) else Seller publishes () {
          next (leader, highest, held, false)
        }
      }
    transfer held to Seller
  }
}
```

The only change is the `checking` clause on `Seller publishes`. The interface and the auction logic are the same.

**Still to test: "no bidder can stop others from bidding."** The previous leader is refunded inside the next bidder's call, and the verifier doesn't prove that the refund will be accepted. If the compiled contract reverts when a transfer fails, a bidder that is a contract refusing payments could block every later bid. Test this against the emitted contract with such a bidder.

If it does block, the usual fix is to record refunds and let bidders withdraw them. That adds an API function and leaves old bids in the contract. It would break your interface and two requirements (refund at once, and hold exactly the highest bid), so I haven't made that change.

**Closing the auction:** only the seller can trigger it after the deadline. If the seller never does, the highest bid stays in the contract. That money is owed to the seller, so no bidder loses anything they should get back.