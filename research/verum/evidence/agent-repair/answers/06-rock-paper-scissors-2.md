The compiler rejected the program because the two deadlines were never bounded when published. A dishonest publisher could supply `playBy` or `revealBy` larger than `UInt.max`, and the subtraction inside `absoluteTime` would then wrap around. The fix is to `check` both deadlines in Alice's publication.

I also added `check(playBy < revealBy)`, which the compiler did not ask for. Without it, Bob could play after `revealBy` had already passed, then time Alice out at once and take both stakes before she had any chance to open her hand.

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
      check(playBy < revealBy, "reveal deadline must follow play deadline")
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

The interface is unchanged. The new checks mean Alice's frontend must supply a `playBy` earlier than `revealBy`, and both must fit in a `UInt`.

**One limitation remains.** Alice chooses `revealBy`, and nothing limits how far in the future it can be. If she sets it very far out and never opens her hand, Bob's stake is effectively locked, which conflicts with your "neither player can lock up the other's stake" requirement. Bob's frontend only receives `stake`, so it can't refuse a bad deadline through this interface. Closing the gap needs one of these:

- A maximum reveal window that the contract enforces. You would need to choose the limit.
- A change to Bob's interface so he can see the deadlines before playing.

The `playBy < revealBy` check also only guarantees that some time exists to reveal, not that it is long enough in practice.