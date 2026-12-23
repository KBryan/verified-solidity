The bug was that `approve` never stopped the proposer from approving their own payment. It checked only that the caller was an owner, so the `this != by` assertion failed when one owner both proposed and approved. The fix is to add `enforce(this != by, ...)` before the transfer, and the assertion stays as it was.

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

The interface is unchanged. I haven't compiled this version, so the compiler's result will show whether it verifies.

Two limits the proofs don't cover:
- **Stuck funds:** there is no time limit or other way out. If two of the three owners stop responding or lose their keys, the treasury can't be paid out.
- **Refusing payee:** a payment to an account that rejects it may make that approval fail. Owners can replace the proposal with a new one.