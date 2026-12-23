The two failed proofs come from the deadlines. `guessBy` and `revealBy` are published by Alice without any bound, so in the model where nobody is honest they can exceed `UInt.max`. The compiler's arithmetic on `absoluteTime(...)` then underflows. The fix is to have the contract check both deadlines where they are received.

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

The only change is the two new `check`s in `checking`. No assertion or `unknowable` was removed or weakened, and the interface is the same.

Passing verification would not cover two things about the deadlines, which the requirements don't specify:

- **Order:** nothing forces `guessBy < revealBy`. If Alice sets `revealBy` earlier, Bob can guess after `revealBy` has passed but before `guessBy`. Alice then can't open the commitment, and Bob takes both stakes.
- **Length:** Alice can set `revealBy` very far in the future. If she then never opens, Bob's stake is stuck until that time. Bob's `guess` function is only given the stake, so his frontend has to read the deadlines from the published data and decline unreasonable ones.

If you want the contract to enforce the order, add `check(guessBy < revealBy)` to the same `checking` block. A maximum length would need a limit that you choose.