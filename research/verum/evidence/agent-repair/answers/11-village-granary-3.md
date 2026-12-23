The mistake is that `members` never went down when someone took a ration. It was still the divisor after part of the grain had gone, so each ration was smaller than the one before. With 90 grain and 3 members, the rations were 30, 20 and 13.

The count now tracks only the members **still waiting** for a ration, and drops by one with each ration. With 90 grain and 3 members, each gets 30.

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

    reduce (grain = 0, hungry = 0)
      invariant balance() == grain, "the granary is the balance"
      while true {
        on api Villager.join()
          checking {
            check(isNone(waiting[this]), "already a member")
            check(hungry < UInt.max, "the village is full")
          }
          as k {
          waiting[this] = true
          k(hungry + 1)
          next (grain, hungry + 1)
        }
        on api Villager.donate(amount)
          checking { check(amount <= UInt.max - grain, "the granary is full") }
          paying amount
          as k {
          k(grain + amount)
          next (grain + amount, hungry)
        }
        on api Villager.takeRation()
          checking {
            check(isWaiting(this), "one ration for each member")
            check(hungry > 0, "nobody is waiting for a ration")
          }
          as k {
          let ration = grain / hungry
          waiting[this] = false
          transfer ration to this
          k(ration)
          next (grain - ration, hungry - 1)
        }
      }
  }
}
```

**Changes**
- `takeRation` now passes on `hungry - 1`.
- The new `check(hungry > 0)` lets the verifier rule out division by zero and underflow. It can't connect the map's entries to the counter by itself. By my reasoning, the check never rejects a waiting member, but that isn't proved.
- `join` now returns the number of members waiting, including the new one, rather than the number who have ever joined. The signatures are unchanged.

**Limits on "equal share"**
- If nobody joins or donates between rations, the shares differ by at most 1 unit because of integer division, and the last member gets the remainder.
- Joining or donating between rations changes the later shares. For example, a member who joins after others have eaten shares only what is left. Strictly equal shares in that case would need joining and donating to close before rations start. That would limit "anyone can join" and "anyone can donate", so I didn't add it.
- A member who takes a ration while the granary is empty receives 0 and has used their one turn. Add `check(grain > 0)` to `takeRation` if you don't want that.