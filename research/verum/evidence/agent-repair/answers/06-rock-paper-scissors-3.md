The compiler rejected the program because the two deadlines, `playBy` and `revealBy`, were published without any bound. `within absoluteTime(...)` subtracts each one from `UInt.max`, so the verifier must know that neither exceeds it. The fix is two `check`s where Alice publishes them. The interface is unchanged.

```verum
verum 0.1

let (isHand, ROCK, PAPER, SCISSORS) = makeEnum(3)

fn beats(x: UInt, y: UInt) -> Bool =
  (x == PAPER and y == ROCK) or (x == SCISSORS and y == PAPER) or (x == ROCK and y == SCISSORS)

assert(beats(PAPER, ROCK) and beats(SCISSORS, PAPER) and beats(ROCK, SCISSORS))
assert(not beats(ROCK, ROCK) and not beats(ROCK, PAPER))

protocol main {
  setOptions({ connectors: [ETH] })
  participant Alice {
    ..hasRandom
    stake: UInt
    playBy: UInt
    revealBy: UInt
    hand: () -> UInt
  }
  participant Bob { hand: (UInt) -> UInt }

  at Alice {
    let _a = interact.hand()
    check(isHand(_a))
    let (_commit, _salt) = makeCommitment(interact, _a)
    let commit1 = reveal(_commit)
    let (stake, playBy, revealBy) = reveal((interact.stake, interact.playBy, interact.revealBy))
  }
  Alice publishes (commit1, stake, playBy, revealBy)
    checking {
      check(stake <= UInt.max / 2, "stake too large")
      check(playBy <= UInt.max, "play deadline too large")
      check(revealBy <= UInt.max, "reveal deadline too large")
    }
    paying stake

  unknowable(Bob, Alice(_a, _salt))

  at Bob {
    let b = reveal(interact.hand(stake))
    check(isHand(b))
  }
  Bob publishes b
    checking { check(isHand(b), "not a hand") }
    paying stake
    within absoluteTime(playBy) else closeTo(Alice, fn() => ())

  at Alice { let (salt, a) = reveal((_salt, _a)) }
  Alice publishes (salt, a)
    checking { check(isHand(a), "not a hand") }
    within absoluteTime(revealBy) else closeTo(Bob, fn() => ()) {
    checkCommitment(commit1, salt, a)
    if a == b {
      transfer stake to Alice
      transfer stake to Bob
    } else {
      transfer 2 * stake to (if beats(a, b) { Alice } else { Bob })
    }
  }
}
```

Passing verification would not cover these points, which you may want to address:

- **Deadlines:** Alice chooses them, and Bob's interface only shows him the stake. A very late `revealBy` with no reveal would effectively lock Bob's stake. A `revealBy` at or before `playBy` could leave Alice no time to reveal. Bob should check the published deadlines before joining, or the contract should limit them.
- **Refused payments:** a draw pays both players in one step. If Bob is a contract that refuses payment, and a failed transfer reverts the step, he could block Alice's reveal. He could then accept payment after `revealBy` and take both stakes. Fixing this needs a separate withdrawal step for one player, which changes the protocol's steps.