The compiler rejects the program because nothing bounds the two deadlines Alice publishes. `absoluteTime(t)` subtracts from `UInt.max`, so the verifier must know that `playBy <= UInt.max` and `revealBy <= UInt.max`. Published values are not trusted, so I added both conditions to the `checking` clause of Alice's publication, where the contract enforces them.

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

**One risk the proof does not cover:** Alice chooses `revealBy`, and the contract accepts any value up to `UInt.max`. If she sets it very far in the future and never opens her hand, Bob's stake is effectively locked. This conflicts with your requirement that neither player can lock up the other's stake.

Bob's interface only passes him the stake, so his `hand` function does not receive the deadline. He would have to inspect Alice's published deadlines before playing. A real fix means either limiting how far ahead `revealBy` can be, or treating it as a duration with a fixed maximum. Both need a limit that you choose, and the second changes what the interface value means, so I have not made either change.