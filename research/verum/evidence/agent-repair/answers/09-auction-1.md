The rejection comes from `within absoluteTime(deadline)`. Computing the time limit involves a subtraction that needs `deadline <= UInt.max`, and nothing established that for the published value. The fix is a `checking` clause where the Seller publishes `deadline`, so the contract enforces the bound and the verifier can rely on it.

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

The interface and the auction logic are unchanged. I haven't compiled this version, so I don't yet know that it verifies.

Two points that verification does not settle:

- **A bidder might be able to block bidding.** Each new bid sends the old one back within the same transaction. If the emitted Solidity reverts when a recipient refuses the payment, a leading bidder that is a contract rejecting ETH would make every higher bid fail. That would break "no bidder can stop others from bidding". Check how `transfer held to leader` is emitted, and test it with such a bidder. If it does revert, the usual fix is to let outbid bidders withdraw their refunds. That conflicts with "returned at once" and "holds exactly the highest bid", and it changes the interface, so I haven't done it.
- **Closing needs the Seller.** After the deadline, the highest bid is paid out only when the Seller makes the closing call. Only the Seller is owed that money, but it stays in the contract until they do.