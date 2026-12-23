The compiler error came from `use` having no `Sword` arm. There was also a second bug it didn't report: a potion with 0 doses still gave 10 points.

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
      if doses > 1 { ({ left: Potion { doses: doses - 1 }, points: 10 }) }
      else if doses == 1 { ({ left: Empty, points: 10 }) }
      else { ({ left: Empty, points: 0 }) }
    Sword { damage } => ({ left: Sword { damage }, points: damage })
  }

assert(use(Potion { doses: 1 }).points == 10)
assert(use(Potion { doses: 0 }).points == 0)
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
- **Sword:** added the missing arm. It returns the sword's damage and leaves the sword in place, so it can be used any number of times.
- **Empty potion:** `takePotion(0)` is allowed by the interface, and the old `else` branch awarded it 10 points. A potion now gives points only while it has doses, and a 0-dose potion returns 0 and becomes `Empty`.
- **Assertion:** added one for the 0-dose case. The existing assertions are unchanged, and so is the interface.

I haven't compiled this version.