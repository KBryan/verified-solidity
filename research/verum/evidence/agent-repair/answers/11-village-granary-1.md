The mistake is that `members` never goes down when someone takes a ration. The next share is then the reduced grain divided by all members, so shares shrink. With 90 grain and 3 members, the rations are 30, 20 and 13 instead of 30 each.

The compiler's error comes from a related gap. The verifier cannot infer from the `waiting` map that a waiting member means the count is above zero.

```verum
verum 0.1

protocol main {
  setOptions({ connectors: [ETH] })
  participant Founder { }
  api Villager {
    join: () -> UInt
    donate: (UInt) -> UInt
    takeRation: () -> UInt
  }

  Founder publishes () {

    let waiting = Map.new(Bool)
    fn isWaiting(who: Address) -> Bool = fromSome(waiting[who], false)

    reduce (grain = 0, members = 0, unfed = 0)
      invariant balance() == grain and unfed <= members, "the granary is the balance"
      while true {
        on api Villager.join()
          checking {
            check(isNone(waiting[this]), "already a member")
            check(members < UInt.max, "the village is full")
          }
          as k {
          waiting[this] = true
          k(members + 1)
          next (grain, members + 1, unfed + 1)
        }
        on api Villager.donate(amount)
          checking { check(amount <= UInt.max - grain, "the granary is full") }
          paying amount
          as k {
          k(grain + amount)
          next (grain + amount, members, unfed)
        }
        on api Villager.takeRation()
          checking {
            check(isWaiting(this), "one ration for each member")
            check(unfed > 0, "no member is waiting")
          }
          as k {
          let ration = grain / unfed
          waiting[this] = false
          transfer ration to this
          k(ration)
          next (grain - ration, members, unfed - 1)
        }
      }
  }
}
```

**Changes**
- A new counter, `unfed`, holds the number of members who have not yet taken a ration. It goes up on `join` and down on `takeRation`, and the ration is `grain / unfed`.
- `members` still counts everyone who has joined, so `join` returns the same value as before.
- `check(unfed > 0)` rules out division by zero and underflow. It should never reject a real waiting member, because each one is counted in `unfed`, but that link between the map and the counter is my reasoning and not something the verifier proves.
- The invariant now also states `unfed <= members`, so `unfed + 1` cannot overflow.

**What "equal share" means here**
- If nobody joins or donates during the handout, the waiting members get equal shares, apart from integer rounding. With 100 grain and 3 members, the rations are 33, 33 and 34.
- Because joining and donating stay open at all times, someone who takes a ration after a new join or donation can get a different amount from someone who took one earlier. A member can therefore gain or lose by choosing when to claim.
- Making shares equal across the whole contract would need a registration period that closes before rations start. That would restrict "anyone can join" and "anyone can donate", so I did not add it.