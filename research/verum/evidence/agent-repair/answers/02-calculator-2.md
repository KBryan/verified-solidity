The failure is in `divide`: nothing stopped a caller from passing `b = 0`, so the verifier could not prove `b > 0` for `a / b`. The fix is a `checking` clause on that API case:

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

- **Division by zero:** the contract now enforces `check(b != 0)`, so a call with `b = 0` is refused. The verifier can also rely on it when proving `a / b` safe.
- **Average:** I left it unchanged. `min + (max - min) / 2` rounds down and cannot overflow.
- **Interface:** it is the same, and both functions can still be called by anyone, any number of times.

I couldn't run the compiler here, so this corrected version has not yet been verified.