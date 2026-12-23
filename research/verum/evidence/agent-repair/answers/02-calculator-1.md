The failure was in `divide`: nothing stopped a caller from passing `b = 0`, so the verifier could not prove `b > 0` at `a / b`.

```verum
verum 0.1

fn min(a: UInt, b: UInt) -> UInt = if a < b { a } else { b }
fn max(a: UInt, b: UInt) -> UInt = if a < b { b } else { a }

fn average(a: UInt, b: UInt) -> UInt = min(a, b) + (max(a, b) - min(a, b)) / 2

assert(average(2, 6) == 4)
assert(average(6, 2) == 4)
assert(average(7, 7) == 7)

protocol main {
  setOptions({ connectors: [ETH] })
  participant Owner { }
  api Calc {
    average: (UInt, UInt) -> UInt
    divide: (UInt, UInt) -> UInt
  }

  Owner publishes () {
    reduce ()
      invariant balance() == 0
      while true {
        on api Calc.average(a, b) as answer {
          answer(average(a, b))
          next ()
        }
        on api Calc.divide(a, b)
          checking { check(b != 0, "cannot divide by zero") }
          as answer {
          answer(a / b)
          next ()
        }
      }
  }
}
```

**The fix:** I added `checking { check(b != 0, ...) }` to the `divide` case. The contract enforces this, so a call with `b = 0` is refused, as your requirements ask. The verifier can then rely on `b != 0` at the division.

Everything else, including the interface, is unchanged. `average` rounds down and cannot overflow, because it subtracts before halving. I haven't compiled this version; you'll get that result when it runs.