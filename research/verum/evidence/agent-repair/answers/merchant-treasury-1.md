The `Owner.spend` case never checked that the treasury holds enough. It could try to transfer more than the balance, and compute `treasury - amount` below zero. The fix is to add `check(amount <= treasury, ...)` to its `checking` clause.

```verum
verum 0.1

protocol main {
  setOptions({ connectors: [ETH] })
  participant Merchant { }
  api Customer { pay: (UInt) -> UInt }
  api Owner { spend: (UInt) -> UInt }

  Merchant publishes () {
    reduce (treasury = 0)
      invariant balance() == treasury, "the treasury is the balance"
      while true {
        on api Customer.pay(amount)
          checking { check(amount <= UInt.max - treasury, "the treasury is full") }
          paying amount
          as k {
          k(treasury + amount)
          next treasury + amount
        }
        on api Owner.spend(amount)
          checking {
            check(this == Merchant, "only the merchant")
            check(amount <= treasury, "the treasury does not hold enough")
          }
          as k {
          assert(this == Merchant, "only the merchant spends")
          transfer amount to Merchant
          k(treasury - amount)
          next treasury - amount
        }
      }
  }
}
```

The interface is unchanged. How this meets the requirements:

- **Paying in:** anyone can call `Customer.pay` and gets back the new balance. The one limit is that the total can't exceed `UInt.max`, which prevents overflow.
- **Spending:** only the merchant can call `Owner.spend`, and the money goes to the merchant. The merchant's call is accepted when `amount <= treasury` and rejected otherwise. It returns the remaining balance.
- **Repeated use:** the loop never ends, and its invariant keeps `treasury` equal to the contract's balance.

The verifier proves safety properties such as sufficient balance and no overflow or underflow. It doesn't by itself prove that every valid spend is accepted. That follows from the two `check`s being the only conditions on `spend`, so it's worth testing on the compiled contract.