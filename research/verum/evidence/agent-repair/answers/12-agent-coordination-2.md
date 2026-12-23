**The mistake:** `Agent.execute` had no check on the phase. Anyone could execute while the phase was still `Proposed`, even if only one worker or neither had accepted, and both workers would be paid. The verifier rejected this because that round moves to `Executed` without `one and two`, which breaks the invariant.

**The fix:** `execute` now has a `checking` clause that requires `ready(phase)`. The invariant and assertion are unchanged, and so is the interface.

```verum
verum 0.1

type Phase = | Proposed | Ready | Executed | Cancelled

protocol main {
  setOptions({ connectors: [ETH] })
  participant Proposer {
    first: Address
    second: Address
    share: UInt
    deadline: UInt
  }
  api Worker { accept: () -> Bool }
  api Agent {
    execute: () -> ()
    cancel: () -> ()
  }

  at Proposer {
    let (first, second, share, deadline) =
      reveal((interact.first, interact.second, interact.share, interact.deadline))
  }
  Proposer publishes (first, second, share, deadline)
    checking {
      check(first != second, "two different workers")
      check(share <= UInt.max / 2, "share too large")
      check(deadline <= UInt.max, "the deadline is a block number")
    }
    paying 2 * share {
    fn open(p: Phase) -> Bool = match p { Proposed => true, Ready => true, _ => false }
    fn ready(p: Phase) -> Bool = match p { Ready => true, _ => false }
    fn executed(p: Phase) -> Bool = match p { Executed => true, _ => false }

    reduce (phase = Proposed, one = false, two = false)
      invariant balance() == 2 * share, "the reward is held until the end"
      invariant (if ready(phase) or executed(phase) { one and two } else { true }), "ready means both accepted"
      while open(phase) {
        on api Worker.accept()
          checking { check(this == first or this == second, "only a named worker") }
          as k {
          let one1 = one or this == first
          let two1 = two or this == second
          k(one1 and two1)
          next (if one1 and two1 { Ready } else { Proposed }, one1, two1)
        }
        on api Agent.execute()
          checking { check(ready(phase), "both workers must accept first") }
          as k {
          k(())
          next (Executed, one, two)
        }
        on api Agent.cancel()
          checking {
            check(this == Proposer, "only the proposer")
            check(not ready(phase), "too late: both workers accepted")
          }
          as k {
          k(())
          next (Cancelled, one, two)
        }
        within absoluteTime(deadline) else Proposer publishes () {
          next (Cancelled, one, two)
        }
      }
    if executed(phase) {
      assert(one and two, "nobody is paid without both acceptances")
      transfer share to first
      transfer share to second
    } else {
      transfer 2 * share to Proposer
    }
  }
}
```

Two behaviours to be aware of:

- **Unexecuted reward:** if both workers accept but nobody executes before the deadline, the proposer gets the whole reward back. This follows your requirements as written.
- **Reclaiming after the deadline:** the refund isn't automatic. The proposer has to send the timeout transaction.