The mistake was in `heal`: it returned `h + n` without capping it at 100, so it broke the `Health` refinement (`hp <= 100`) and the assertion `heal(90, 50) == 100`.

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

The new `heal` compares `n` with the remaining room, `100 - h`, rather than computing `h + n` first. This matters because a very large `n` could overflow the addition. The subtraction can't underflow, since `h <= 100`, and the addition only happens when the result is below 100.

The interface, the assertions, the refinement and the invariants are unchanged. Both APIs remain open to anyone, as the requirements ask. I couldn't compile it here, so the verifier still needs to confirm it.