# Fix: the time of the step before, in a loop that starts in the first step

Status on 2027-01-02: **proposed**, and implemented in the pull request that adds it.

## Problem

This Verum program is refused with "time does not go back":

```verum
Owner publishes deadline {
  reduce (late = false, last = 0)
    invariant not late or last >= deadline, "x"
    while true {
      on api A.poke() as k {
        let now = thisConsensusTime()
        assert(now >= last, "time does not go back")
        k(())
        next (late or now >= deadline, now)
      }
    }
}
```

That is right: `last` is a loop variable, and the verifier knows of it only what the invariant says.

The natural repair, `invariant last <= lastConsensusTime()`, is refused with RE0027, "Cannot inspect consensus time until after first publication".
The publication has happened, so the message is wrong.
The invariant is also false: after a round, `last` is the time of this step, and `lastConsensusTime()` is the time of the step before, which can be earlier.

## Cause

`lastConsensusTime()`, `lastConsensusSecs()`, `baseWaitTime()` and `baseWaitSecs()` are set at each `commit()` (`DK_LiftBoundary` in `hs/src/Reach/Linearize.hs`).
In the first consensus step, nothing has set them yet, and `ensure_can_wait` in `hs/src/Reach/Eval/Core.hs` refuses them.
It refuses them with the message of the case before the first publication.
A loop that starts in the first step evaluates its invariant in that step, at its first entry.

## Solution

Only the message changes.
When the first publication has happened, RE0027 now says:

> Cannot use lastConsensusTime() in the first consensus step: it refers to the step before this one, and there is none. Use thisConsensusTime() for this step.

With `invariant last <= thisConsensusTime()`, the program verifies, with 0.1.24 too.
After the first step, `lastConsensusTime()` could already be used in an invariant, and still can.

The docs say what each primitive refers to, and that in a loop a variable that holds an earlier time needs such an invariant.

## Invariants

1. What is refused, and what is proved, does not change. Only the text of one error does.
2. A false claim about the time of the step before is refused: `hs/t/n/time_loop_last.rsh`.
3. The program above needs an invariant, and verifies with one: `hs/t/n/verum_time_reduce.verum`, `hs/t/y/verum_time_reduce.verum`, `hs/t/y/time_loop_last.rsh`.
4. In the first step, the error says to use `thisConsensusTime()`: `hs/t/n/verum_time_first_step.verum`.

## What it breaks

Nothing. The error code is still RE0027.

## Rejected

- **Give `lastConsensusTime()` a value in the first step**, such as `thisConsensusTime()` or 0.
  There is no step before the first, so any value is made up, and a program could prove things from it that are not about the chain.
  It would also change what the contract computes.
- **Let the verifier assume, at the head of a loop, that `lastConsensusTime() <= thisConsensusTime()`.**
  It is true, and it is proved already when it is in the invariant (`hs/t/y/time_loop_last.rsh`).
  It would not prove the program above: what is missing there is a fact about `last`, which only the program knows.
  It would add an assumption in `hs/src/Reach/Verify/`, for no program that needs it.
- **Let the verifier know, without an invariant, that a round's time is at least that of the round before.**
  It knows this already: each step is compared with the one before, also across a loop (`hs/t/y/time_order.rsh`).
