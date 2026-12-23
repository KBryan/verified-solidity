The bug was in `heal`. It returned `h + n` without capping it, so `heal(90, 50)` gave 140 and broke the `Health` refinement (`hp <= 100`). `heal` now stops at 100:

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

The comparison is written as `n >= 100 - h` rather than `h + n >= 100` because a very large `n` would overflow the addition. The subtraction can't underflow, since `h` is at most 100.

The interface, assertions, refinement and invariants are unchanged. I haven't compiled this version here, so the compiler run will confirm whether it verifies.

As before, `hit` and `drink` are open to anyone, as you required, but only after `Game` has made its initial publish.