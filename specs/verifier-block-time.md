# Fix: the verifier assumes how many blocks are between two steps

Status on 2026-12-27: **approved** by the maintainer, and implemented in #182.

This describes a flaw that can be exploited in deployed contracts. It is published with the fix, and not before.

## Problem

Between two steps, the verifier assumed that:

- the time of the second (`thisConsensusTime`, the number of its block) is **exactly** that of the first plus 1;
- the time and the seconds of the first step are 0.

The contract checks neither, and neither is true.
Two steps can be in one block, any number of blocks can be between them, and no contract is deployed in block 0.

So a time lock contradicts what is assumed, and anything can be proved after it:

```verum
call Guest.start() as k1 { let t1 = thisConsensusTime(); k1(()) }
call Guest.claim() as k2 {
  enforce(thisConsensusTime() >= t1 + 10, "too early")
  assert(this == Host, "only the Host is paid")   // proved, and false
  transfer 1000 to this
  k2(1000)
}
```

The Solidity that 0.1.15 emits for this paid a stranger, in Foundry.
A second contract, proved to pay at most 5, paid 1000 after 200 blocks; after 201 its step reverted, and the money was stuck.

A program is affected if it uses `thisConsensusTime`, `lastConsensusTime`, `baseWaitTime` or `relativeTime`, or the seconds of its first step.
In a loop, what is known of the time comes from the invariant, so fewer false claims can be proved there, but `hs/t/n/time_loop.rsh` was one.

## Cause

`df_step` in `hs/src/Reach/Linearize.hs` adds a `DLE_TimeOrder` to every step, with `PGT` for the time and `PGE` for the seconds.
In `hs/src/Reach/Verify/SMT.hs`, `PGT` became `now = last + 1`, and the lack of an earlier step became `now = 0`, for both.
It is in the first commit of this repository, so it is probably in Reach as well; I have not checked upstream.

## Solution

Both use `PGE`, and nothing is assumed about the first step.
That time does not go back is what a network guarantees, and what the seconds already relied on.

A strict `>` between steps would be smaller, and is still false: two transactions can be in one block.

No contract changes, except that some are now refused. The generators do not read `DLE_TimeOrder`.

## Invariants

1. Nothing false about the time between steps is proved: `hs/t/n/time_lock.verum`, `time_between_steps.rsh`, `time_loop.rsh`.
2. Nothing is proved about the time of the first step: `hs/t/n/time_first_step.rsh`.
3. That time does not go back is still proved, also in and after a loop: `hs/t/y/time_order.rsh`.
   In a loop, a variable that holds an earlier time needs an invariant that relates it to `thisConsensusTime()`, as any loop variable does: `hs/t/y/verum_time_reduce.verum`, `hs/t/n/verum_time_reduce.verum`.

## What it breaks

- `examples/thisConsensusTime` and `examples/baseWaitTime` claimed that the time increases. They now claim that it does not go back.
- With verified arithmetic, `thisConsensusTime() + n` and `relativeTime(n)` need `enforce(thisConsensusTime() <= UInt.max - n)` in the step whose time is used. The guides already advised this. Before, it was not needed near the start of a program, where the time was thought to be a small number.

## Rejected

Assuming that block numbers and timestamps are far below `UInt.max`, so that a small `n` needs no guard.
It is true of real networks, but it is one more thing to trust, and it is not needed for this correction.

## Not covered

- Chains on which `block.number` can go back, if there are any.
- `didSend`, and the other facts about a step that the verifier takes from the network.
