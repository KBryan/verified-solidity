# Fix: the members of a class have values of their own

Status on 2026-12-30: implemented on a local branch, and not reviewed by a maintainer yet.

> This describes a gap in released versions, 0.1.21 among them. It is to be published with the correction, and not before.

## Problem

A `ParticipantClass` has many members, and each runs the class's local code with values of its own.
The honest mode of the verifier reads that code once, and took each publication of the class to carry the values of that one reading.
So two publications came from the same member:

```js
C.only(() => { const _x = interact.x; const x1 = declassify(_x); });
C.publish(x1);
commit();
C.only(() => { const x2 = declassify(_x); });
C.publish(x2);
require(x1 == x2);                 // proved, and false if two members send
```

It is worse if the second member checks that it is another one, which is a sensible thing to do. That contradicts the first reading, and then every later `require` is proved:

```js
C.only(() => { const x2 = declassify(_x); assume(x2 != x1); });
C.publish(x2);
require(x1 == 77);                 // proved, for free
```

Affected: `require` in consensus steps, and claims in the local code of a class. Other claims in consensus steps are also proved with nobody honest, where none of this is assumed.
The contract checks each `require` when it runs, so nobody gets past one. An honest member's call can be refused where that was proved not to happen.
I know of no way to take money through this, and have not searched for one beyond these claims.

An API is not affected in this way: a call cannot use the private values of an earlier one (`RAPI0004`).

## Solution

In `hs/src/Reach/Verify/SMT.hs`, honest mode only:

1. Note all that is said to the solver about a class's private values: declarations and assumptions of its local code, and its `interact` values (`ctxt_private`).
2. Where the class sends, say it all again under new names. This copy is the member that sends (`smtMember`). What is published, paid and assumed there is the copy's.
3. The one reading stays as it is, for any member. It is not tied to what was published.
4. If two senders have the same address, their values are the same.

Point 4 is an assumption: **one address is one member, with one frontend.** Without it, a member that shows with `assume(this == first)` that it sent before would be refused, though it is right. Somebody who runs two frontends with the same account and different values breaks it, as they do for a `Participant`.

A copy is needed for each publication of a class, and each has the whole history, so the cost grows with the square of the number of publications in a row.

In a counterexample, what a class published is shown as a value, without the local expression, because the local code that is shown is not that of the sender.

## Tests

| Program | Before | After |
|---|---|---|
| `hs/t/n/class_two_members.rsh` | verifies | refused, "same" |
| `hs/t/n/class_conflict.rsh` | verifies | refused, "nonsense" |
| `hs/t/n/class_local.rsh`: a member takes a published value for its own | verifies | refused, "mine" |
| `hs/t/y/class_members.rsh`: a member relies on what it checked itself, or shows that it is the same one | verifies | verifies |

1379 programs of the repository, with `--sol`, 43 of them with classes: 1374 give the same verdict, theorems, failures and emitted files. 5 did not finish in 60 s with either compiler, and were not compared. The time is the same.

`check-goldens.py`, with Algorand's `goal`: all pass. One golden from before changes, `class_addr`, which is refused as before with another counterexample. `check-verum-regressions.py`: 95 passed. `check-verum-false-claims.py 9000 160`: every false claim that was seen is refused.

Two mistakes made on purpose fail a test: no copy for each publication (the three programs in `hs/t/n`), and leaving out point 4 (`class_members`).

## Not covered

- In local code, `this` is not known to be the same address in two steps. So a claim there that needs it is refused, though it is true.
