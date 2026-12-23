The mistake was in `divide`: nothing stopped a caller from passing `b = 0`, so the verifier couldn't prove `a / b` safe. I added a `checking` clause that refuses a zero divisor. The contract enforces it on every call, and the proof can then rely on it.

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

The interface is unchanged. `average` needed no fix: it starts from the smaller number and adds half the difference, so it can't overflow and it rounds down. Both calls are still open to anyone, any number of times, once `Owner` has made the initial publication.