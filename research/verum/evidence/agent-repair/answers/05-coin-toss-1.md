The two failures have the same cause: the deadlines were never bounded. `absoluteTime(guessBy)` and `absoluteTime(revealBy)` require each value to be at most `UInt.max`, but the contract accepted whatever was published. The fix is to check both in Alice's `checking` clause, so the contract enforces them when she deploys.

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

The interface and the game logic are unchanged. I haven't compiled this version.

Two limits on the deadlines are not covered by your requirements, so I didn't add them:

- **A very late `revealBy`:** Alice can set it far in the future and then never open, which leaves Bob's stake stuck for practical purposes. This matters for "neither player can lock up the other's stake". Bob's frontend only receives `stake`, so he should read `revealBy` from the deployment before joining. A contract-enforced limit would need a maximum window that you choose.
- **`revealBy` no later than `guessBy`:** the contract accepts this. Bob could then guess after `revealBy` has passed, leaving Alice no time to open, and take both stakes. If such deployments should be refused, add `check(guessBy < revealBy)` to the `checking` clause.