The mistake was that `Customer.buy` never checked the requested quantity against the remaining stock. A buyer could ask for more than was left, which caused both failures:

- `left - quantity` could underflow.
- `quantity * price` could overflow.

The fix is a `checking` clause on the call that requires `quantity <= left`. Since `left <= stock` (the loop invariant) and `stock <= UInt.max / price` (checked at deployment), this bound also rules out the multiplication overflow.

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

The interface is unchanged. I couldn't run the compiler here, so this version still needs to be compiled to confirm that it verifies.

Two behaviours to be aware of, neither of which your requirements rule out:

- **Zero-quantity purchases:** `buy(0)` is accepted. It costs nothing but still emits `sold`. If you don't want that, add `check(quantity > 0)` to the `checking` clause.
- **Merchant refusing payment:** each sale pays the merchant immediately, so if the merchant's address is a contract that rejects payments, sales could fail.