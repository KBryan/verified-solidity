The bug was in `heal`. It returned `h + n` without capping it, so a potion could push health above 100 (90 + 50 = 140), which breaks the `Health` refinement. A very large `n` could also overflow the addition.

```verum
verum 0.1

type Health = { hp: UInt | hp <= 100 }

fn damage(h: Health, n: UInt) -> Health = if n >= h { 0 } else { h - n }
fn heal(h: Health, n: UInt) -> Health = if n >= 100 - h { 100 } else { h + n }

assert(damage(30, 50) == 0)
assert(heal(90, 50) == 100)

protocol main {
  setOptions({ connectors: [ETH] })
  participant Game { }
  api Player {
    hit: (UInt) -> UInt
    drink: (UInt) -> UInt
  }

  Game publishes () {
    reduce (hp = 100)
      invariant balance() == 0
      invariant hp <= 100, "health is in range"
      while true {
        on api Player.hit(n) as k {
          let now = damage(hp, n)
          k(now)
          next now
        }
        on api Player.drink(n) as k {
          let now = heal(hp, n)
          k(now)
          next now
        }
      }
  }
}
```

The fix compares `n` with the remaining room, `100 - h`, before adding. The subtraction can't underflow because `h <= 100`, and `h + n` only runs when the sum is below 100. This caps health at 100 and accepts any `n` without rejecting the call.

The interface and all the assertions and invariants are unchanged. Anyone can still call `hit` and `drink`, as the requirements ask.