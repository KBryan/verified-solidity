The proposer could approve their own payment. `approve` checked that the caller was an owner, but never that the caller differed from `by`. The failed assertion `two owners agreed` shows this: in the counterexample, `this` and `by` are the same address.

The fix is one added line in the `Pay` arm, `enforce(this != by, ...)`. It goes there because `by` only exists when something is proposed, so approving with nothing proposed still changes nothing. The assertion is unchanged, as is the interface.

```verum
verum 0.1

type Proposal =
  | Nothing
  | Pay { by: Address, payee: Address, amount: UInt }

protocol main {
  setOptions({ connectors: [ETH] })
  participant Deployer { a: Address, b: Address, c: Address }
  api Anyone { deposit: (UInt) -> UInt }
  api Owner {
    propose: (Address, UInt) -> UInt
    approve: (UInt, Address, UInt) -> UInt
  }

  at Deployer { let (a, b, c) = reveal((interact.a, interact.b, interact.c)) }
  Deployer publishes (a, b, c)
    checking { check(a != b and b != c and a != c, "three different owners") } {
    fn isOwner(who: Address) -> Bool = who == a or who == b or who == c

    reduce (funds = 0, count = 0, proposal = Nothing)
      invariant balance() == funds, "the treasury is the balance"
      while true {
        on api Anyone.deposit(amount)
          checking { check(amount <= UInt.max - funds, "the treasury is full") }
          paying amount
          as k {
          k(funds + amount)
          next (funds + amount, count, proposal)
        }
        on api Owner.propose(payee, amount)
          checking {
            check(isOwner(this), "only an owner")
            check(count < UInt.max, "no numbers are left")
          }
          as k {
          k(count + 1)
          next (funds, count + 1, Pay { by: this, payee, amount })
        }
        on api Owner.approve(id, to, value)
          checking { check(isOwner(this), "only an owner") }
          as k {
          let left = match proposal {
            Nothing => funds
            Pay { by, payee, amount } => {
              enforce(this != by, "the proposer cannot approve")
              enforce(id == count and to == payee and value == amount, "the payment that was approved")
              enforce(amount <= funds, "not enough funds")

              assert(isOwner(this) and this != by, "two owners agreed")
              assert(id == count and to == payee and value == amount, "on this payment")
              transfer amount to payee
              funds - amount
            }
          }
          k(left)
          next (left, count, Nothing)
        }
      }
  }
}
```