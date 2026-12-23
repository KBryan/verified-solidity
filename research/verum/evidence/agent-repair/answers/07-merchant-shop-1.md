The bug was that `call Customer.buy` never checked the requested `quantity` against the stock left. A caller could ask for any number, so `quantity * price` could overflow and `left - quantity` could underflow. The fix is a `checking` clause on the call:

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

The check gives `quantity <= left <= stock <= UInt.max / price`. That bounds the multiplication and makes the subtraction safe. The contract also enforces it, so an oversized order is refused. The interface is unchanged. I haven't compiled this version; the compiler's run on it will confirm whether it verifies.

Two behaviours you might want to change, neither ruled out by your requirements:
- **Zero quantity:** `buy(0)` is accepted. It costs nothing but still emits `sold`. To refuse it, also check `quantity > 0`.
- **Unsold stock:** there is no time limit and the merchant can't close the shop, so the program stays open until everything is sold. No money gets stuck, because the contract never holds any.