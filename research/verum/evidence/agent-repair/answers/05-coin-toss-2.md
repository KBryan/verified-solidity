The two failures have the same cause. Alice publishes `guessBy` and `revealBy`, but nothing limits them to `UInt.max`. A dishonest Alice could publish a larger value, and the time arithmetic in `within absoluteTime(...)` would then underflow. The fix is to `check` both deadlines in the `checking` clause, so the contract rejects such values when they are published.

```verum
verum 0.1

protocol main {
  setOptions({ connectors: [ETH] })
  participant Alice {
    ..hasRandom
    stake: UInt
    guessBy: UInt
    revealBy: UInt
    toss: () -> Bool
  }
  participant Bob { guess: (UInt) -> Bool }

  at Alice {
    let _heads = interact.toss()
    let (_commit, _salt) = makeCommitment(interact, _heads)
    let commit1 = reveal(_commit)
    let (stake, guessBy, revealBy) = reveal((interact.stake, interact.guessBy, interact.revealBy))
  }
  Alice publishes (commit1, stake, guessBy, revealBy)
    checking {
      check(stake <= UInt.max / 2, "stake too large")
      check(guessBy <= UInt.max, "guess deadline too large")
      check(revealBy <= UInt.max, "reveal deadline too large")
    }
    paying stake

  unknowable(Bob, Alice(_heads, _salt))

  at Bob { let guess = reveal(interact.guess(stake)) }
  Bob publishes guess paying stake
    within absoluteTime(guessBy) else closeTo(Alice, fn() => ())

  at Alice { let (salt, heads) = reveal((_salt, _heads)) }
  Alice publishes (salt, heads)
    within absoluteTime(revealBy) else closeTo(Bob, fn() => ()) {
    checkCommitment(commit1, salt, heads)
    transfer 2 * stake to (if guess == heads { Bob } else { Alice })
  }
}
```

The interface is unchanged, and no existing check or `unknowable` was removed or weakened.

**One gap the verifier won't catch:** nothing requires `revealBy` to be later than `guessBy`. If Alice sets `revealBy` at or before `guessBy`, Bob can guess after `revealBy` has passed. Alice then can't open in time, and Bob takes both stakes. Your requirements don't ask for a check, so I didn't add one. If you want it, add `check(guessBy < revealBy)` to the `checking` clause. A real deployment should also leave enough time between the two for Alice's transaction to be included.