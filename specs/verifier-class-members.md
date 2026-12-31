# Fix: the members of a class have values of their own

Status on 2026-12-31: implemented, and not reviewed by a maintainer yet.
An independent review of the first version found that `didPublish` had the same fault; this version corrects that too.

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

`didPublish()` had the same fault, and there a `Participant` is enough. It was one value for everybody, though it is `true` only for the one who sent. So nonsense follows from a run that really happens:

```js
B.publish();
B.only(() => { const won = didPublish(); });
A.only(() => { const lost = !didPublish(); });
commit();
A.only(() => { assume(lost); });
A.publish(); commit();
B.only(() => { assume(won); });
B.publish();
require(p == 77);                  // proved, for free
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
5. The same goes for the one reading and a sender. So a member that finds that it is the sender can rely on its own values. Its address stays the same in all steps.
6. `didPublish` is one value for each participant whose local code uses it, and for a class it is a private value of the member. If it is `true`, that participant is the sender. It is `false` for one that does not send in that step: its frontend is made with `didSend: false`. The other way round is not assumed: a frontend that loses its connection can take its own publication for somebody else's.

Point 4 is an assumption: **one address is one member, with one frontend.** Without it, a member that shows with `assume(this == first)` that it sent before would be refused, though it is right. Somebody who runs two frontends with the same account and different values breaks it, as they do for a `Participant`.

A copy is needed for each publication of a class, and each has the whole history, so the cost grows with the square of the number of publications in a row.

In a counterexample, what a class published is shown as a value, without the local expression, because the local code that is shown is not that of the sender.

## Tests

| Program | Before | After |
|---|---|---|
| `hs/t/n/class_two_members.rsh` | verifies | refused, "same" |
| `hs/t/n/class_conflict.rsh` | verifies | refused, "nonsense" |
| `hs/t/n/class_local.rsh`: a member takes a published value for its own | verifies | refused, "mine" |
| `hs/t/n/did_publish_members.rsh` | verifies | refused, "same" |
| `hs/t/n/did_publish_conflict.rsh`, with only `Participant`s | verifies | refused, "nonsense" |
| `hs/t/y/did_publish.rsh`: a member relies on having sent | refused | verifies |
| `hs/t/y/class_members.rsh`: a member relies on what it checked itself, or shows that it is the same one | verifies | verifies |

1388 programs of the repository, with `--sol`: 1375 give the same verdict, theorems, failures and emitted files. 6 are the tests of this change that are in the table. 7 did not finish in 60 s with at least one of the compilers, and were not compared there; one of them, `sha256-rawcall`, was compared without the limit, and is the same. The time is the same.

`check-goldens.py`, with Algorand's `goal`: all pass. Three goldens from before change, `class_addr`, `sol_only_reduce_sum` and `rejected-withdraw-all`, which are refused as before with other values in the counterexample. `check-verum-regressions.py`: 98 passed. `check-verum-false-claims.py 30000 160`: every false claim that was seen is refused.

An independent reviewer compared the verifier with simulated runs of random programs: none of about 3800 false claims was proved, and 109 of them were before.

Two mistakes made on purpose failed a test of the first version: no copy for each publication (the three `class_` programs in `hs/t/n`), and leaving out point 4 (`class_members`).

## Cost

A program where a class publishes many times in a row takes longer, up to about ten times in what was measured: 40 publications of 6 values take 34 s, and took 4 s. No claim was left undecided. Programs with only `Participant`s take as long as before.

## Not covered

- Values from an earlier iteration of a loop are not known to be those of the same member.
- A counterexample shows each participant's `didPublish` under the same name, so it can show the value of another participant.
