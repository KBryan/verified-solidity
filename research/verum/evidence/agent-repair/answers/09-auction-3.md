The failure comes from the deadline. Reach computes `UInt.max - deadline` for `within absoluteTime(deadline)`, and nothing stopped the seller publishing a deadline above `UInt.max`. The counterexample uses `2^64`. The fix is a `checking` clause that rejects such a deadline when it is published.

```verum
verum 0.1

protocol main {
  setOptions({ connectors: [ETH] })
  participant Seller { reserve: UInt, deadline: UInt }
  api Bidder { bid: (UInt) -> () }

  at Seller { let (reserve, deadline) = reveal((interact.reserve, interact.deadline)) }
  Seller publishes (reserve, deadline)
    checking { check(deadline <= UInt.max, "deadline is too large") } {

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

The interface is unchanged, and no invariant or check was removed or weakened.

Verification does not cover these points:

- **A bidder might be able to block others.** The refund is pushed to the previous leader inside the next bid. If the leader is a contract that refuses ETH, and the emitted code reverts when a transfer fails, every later bid would fail. That would break "no bidder can stop others from bidding". I haven't checked how this compiler emits `transfer`, so test it with a bidder contract that rejects payments. If it does block, the usual fix is to let bidders withdraw their refunds. That conflicts with "returned at once" and "holds exactly the highest bid" and changes the interface, so you would need to decide which requirement gives way.
- **The seller has to close the auction.** Bids are refused from the deadline on, but the highest bid is paid out only when the seller makes the closing publication.