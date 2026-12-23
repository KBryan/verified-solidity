The compiler rejected the program because `match item` had no `Sword` arm. I also fixed a second bug that it did not report: a potion with 0 doses (possible through `takePotion(0)`) still gave 10 points.

```verum
verum 0.1

type Item =
  | Empty
  | Potion { doses: UInt }
  | Sword { damage: UInt }

type Used = { left: Item, points: UInt }

fn use(item: Item) -> Used =
  match item {
    Empty => ({ left: Empty, points: 0 })
    Potion { doses } =>
      if doses == 0 { ({ left: Empty, points: 0 }) }
      else if doses == 1 { ({ left: Empty, points: 10 }) }
      else { ({ left: Potion { doses: doses - 1 }, points: 10 }) }
    Sword { damage } => ({ left: Sword { damage }, points: damage })
  }

assert(use(Potion { doses: 0 }).points == 0)
assert(use(Potion { doses: 1 }).points == 10)
assert(use(Sword { damage: 7 }).points == 7)

protocol main {
  setOptions({ connectors: [ETH] })
  participant Game { }
  api Player {
    takePotion: (UInt) -> ()
    takeSword: (UInt) -> ()
    use: () -> UInt
  }

  Game publishes () {
    let items = Map.new(Item)
    reduce ()
      invariant balance() == 0
      while true {
        on api Player.takePotion(doses) as k {
          items[this] = Potion { doses }
          k(())
          next ()
        }
        on api Player.takeSword(damage) as k {
          items[this] = Sword { damage }
          k(())
          next ()
        }
        on api Player.use() as k {
          let used = use(fromSome(items[this], Empty))
          items[this] = used.left
          k(used.points)
          next ()
        }
      }
  }
}
```

**Changes:**
- **Sword:** using it returns its damage and leaves the sword in place, so it can be used any number of times.
- **Potion:** 0 doses now gives 0 points, one dose gives 10 and empties the item, and more doses give 10 and remove one. So `n` doses work exactly `n` times.
- **New assertion:** it covers the 0-dose case. The existing assertions and the interface are unchanged.

`takePotion(0)` is still accepted and replaces the player's item with a potion that does nothing. I have not compiled this version here.