The `buy` call never checked that `quantity <= left`. A customer could therefore ask for more than was in stock, which caused both kinds of failure:

- `quantity * price` could overflow.
- `left - quantity` could underflow.

The fix adds `check(quantity <= left)` in the call's `checking` clause. The contract enforces it before the payment is computed.

It also rules out the overflow: `quantity <= left <= stock <= UInt.max / price`.

```verum
verum 0.1

protocol main {
  setOptions({ connectors: [ETH] })
  participant Merchant { price: UInt, stock: UInt }
  api Customer { buy: (UInt) -> UInt }
  view Shop { price: UInt, stock: UInt }
  events Log { sold(Address, UInt) }

  at Merchant { let (price, stock) = reveal((interact.price, interact.stock)) }
  Merchant publishes (price, stock)
    checking {
      check(price > 0, "the price is positive")
      check(stock <= UInt.max / price, "the stock is worth at most UInt.max")
    } {
    Shop.price = price
    loop (left = stock)
      invariant balance() == 0
      invariant left <= stock
      while left > 0 {
        Shop.stock = left
        call Customer.buy(quantity)
          checking { check(quantity <= left, "not enough stock left") }
          paying quantity * price
          as receipt {
          transfer quantity * price to Merchant
          Log.sold(this, quantity)
          receipt(left - quantity)
          next left - quantity
        }
      }
  }
}
```

The interface is unchanged. I haven't compiled this version, since the compiler runs on the answer you receive.

Two behaviors to be aware of, neither of which your requirements rule out:

- **Zero purchases:** `buy(0)` is accepted. It costs nothing and emits `sold` with quantity 0. If that's unwanted, add `check(quantity > 0)`.
- **Merchant rejecting payment:** each sale pays the merchant immediately. If the merchant's account is a contract that refuses payments, every purchase with a nonzero price will fail.