# {#guide-verum} Verum: a simple, functional, verified contract language

Verum is a small contract language built on this compiler's verified core.
A `.verum` file is lowered to Reach and then verified and compiled like any `.rsh` program, so it gets every proof Reach makes: token linearity, sufficient balances, and honest assertions under both participant models.
Verum adds rules of its own on top:

- **Simple.**
  Protocol structure is part of the syntax.
  The compiler inserts `init()`, `commit()` and `exit()` from that structure, so they cannot be forgotten or misplaced.
- **Functional.**
  Everything is an expression and every value is immutable.
  The language has algebraic data types with exhaustive `match`, records, lambdas and pipelines, and loops are folds.
- **Safe.**
  Arithmetic verification is always on: overflow, underflow and division by zero are proved impossible on every compile.
  Type annotations are checked, and refinement types are proof obligations.

`verumc`, `reach compile` and `reach sol` accept `.verum` files directly.
`.verum`, `.rsh` and `.rmo` files can import each other.
The normative grammar is `hs/grammar/Verum.g4`.

New to Verum?
The [tutorial](##tut-verum) builds a game step by step, the [reference](##guide-verum-reference) lists every form, type and built-in function, and [Frontends](##guide-verum-frontend) shows the JavaScript that runs a program.
[Tests](##guide-verum-tests) can be written in Verum too, for what the verifier does not prove.
An experiment uses Verum to look for bugs in contracts that are [already deployed](##guide-verum-hunt).

## A first program

```verum
verum 0.1

fn feeOf(amt: UInt, bps: UInt) -> UInt = amt * bps / 10000

protocol main {
  setOptions({ connectors: [ETH] })
  participant Owner { bps: UInt }
  api Payer by anyone { pay: (Address, UInt) -> UInt }

  at Owner { let bps = reveal(interact.bps) }
  Owner publishes bps checking { check(bps <= 10000, "fee is at most 100%") } {
    reduce ()
      invariant balance() == 0, "holds no funds"
      while true {
        on api Payer.pay(to, amt)
          checking { check(amt <= UInt.max / 10000, "amount too large") }
          paying amt
          as k {
          let fee = feeOf(amt, bps)
          transfer fee to Owner
          transfer amt - fee to to
          k(fee)
          next ()
        }
      }
  }
}
```

To install the compiler and compile your first contract, from a failing proof to emitted Solidity, see [Getting started](##guide-verified-solidity-start).

This is `examples/fee-splitter-verum`, a port of `examples/verified-fee-splitter`.
Its ABI is the same as the original's, and it checks the same 26 theorems under `reach sol`.
[Verified Solidity examples](##guide-verified-solidity-examples-verum) lists the others, by what you want to write.

## The expression language

Items are separated by newlines (or `;`), including a protocol's declarations.
Only spaces and tabs separate tokens, and names use only ASCII letters, digits and `_`.
Comments and strings may use any other text, except what an editor shows as a line break or a change of direction: a carriage return not followed by a newline, U+2028, U+2029 and the bidirectional controls.
So no invisible character, look-alike letter or reordered text can make a line read differently from what it does.
A string is the text between its quotes, and has no escapes: it may not contain `"`, `\` or a line break.
`_` is not a name: it ignores a value, as a pattern or a parameter (`fn(_) => 0`).
Numbers are decimal (`1_000`, never starting with `0` unless they are `0`) or hexadecimal (`0xff_ff`); `_` separates digits, one at a time.
A line continues when it ends in an operator, `,`, `=`, `=>` or an open bracket, and when the next line starts with `|>`, `.`, `else`, `and`, `or`, `publishes`, `{` or a clause keyword (`allowing`, `checking`, `paying`, `within`, `invariant`, `while`, `as`, `when`, `then`).
Comments start with `//`.

- `let x = e` binds a value.
  Patterns can be tuples `(a, b)`, records `{ a, b }` or `_`.
  A name is never reassigned and never shadowed.
- `fn f(a: UInt, b: UInt) -> UInt = e`, or a block whose last expression is the result.
  Parameters of module-level functions need types.
  A function may not call itself.
- `fn(a) => e` and `fn(a) { ... }` are lambdas.
- `if c { a } else { b }` is an expression.
- `x |> f(a)` is `f(x, a)`: the piped value is the first argument, which matches Reach's collection-first library (`xs |> Array.map(f)`).
- The operators are `or`, `and` and `not`; the comparisons `==`, `!=`, `<`, `<=`, `>` and `>=`, which do not chain; `+` and `-`; and `*`, `/` and `%`.
- `==` and `!=` compare two values of the same type, of any type.
  Values of different types are a type error, not unequal: `b == 0` for a `Bool` is refused, as is a `Bytes(4)` compared with `"ab"` (a `Bytes(2)`).
  Compare a `UInt256` with `UInt256(n)`, not a plain number.
  Types themselves (`typeOf(x) == UInt`) cannot be compared.
  The error is reported on the comparison's line; its column refers to the generated Reach code.
  `/` is unsigned integer division and truncates.
- `(a, b)` and `[a, b]` are tuples, as in Reach.
  Arrays are built with `array(UInt, [1, 2, 3])`.
- `{ x: 1, y }` is a record, and `{ ..r, x: 2 }` is a copy of `r` with `x` changed.
  The spread comes first: in `{ x: 2, ..r }`, `r.x` would replace the 2, so Verum refuses it.
  After `=>`, a `{` opens a block, so a lambda that returns a record is written `fn(x) => ({ a: x })`.
- `Map.new(UInt)` and `Set.new()` create a map and a set.

### Algebraic data types and `match`

```verum
type Shape =
  | Circle { r: UInt }
  | Square(UInt)
  | Empty

fn area(s: Shape) -> UInt =
  match s {
    Circle { r } => 3 * r * r
    Square(side) => side * side
    Empty => 0
  }
```

A data type is Reach's `Data`, and its constructors are ordinary bindings: `Circle { r: 2 }`, `Square(3)`, `Empty`.
Constructors from another module are called as functions: `Circle({ r: 2 })`.
`match` is Reach's `.match`, so it must cover every variant (or end with `_`).

Patterns nest, match tuples, and take guards; the first arm that matches wins:

```verum
fn larger(a: Maybe(UInt), b: Maybe(UInt)) -> UInt =
  match (a, b) {
    (Some(x), Some(y)) if x > y => x
    (_, Some(y)) => y
    (Some(x), _) => x
    _ => 0
  }
```

- A name that starts with a capital letter is a constructor (`None`, `Empty`) and any other name binds the value there (`x`); `_` matches anything.
  So constructors must start with a capital letter.
  At the top of an arm, outside a match on literals, a lowercase name may only be the last arm and has no guard, since it could be a lowercase constructor of an imported type; write `_` and use the matched value instead.
- A number (`0`, `0x10`) matches a `UInt` equal to it, and `true` or `false` matches that `Bool`.
  Numbers compare by value, so `0x10` and `16` are the same pattern.
  A match on numbers needs a last arm for every other value, such as `_ => ...` or `n => ...`; a match on a `Bool` must cover both.
  There are no string patterns: compare in a guard, as in `s if s == "ab" => ...`.
- `C { f: p, g }` matches record fields: `g` binds field `g`.
  A field that is left out may hold anything, and a field may not be written twice.
- A guard, `if e`, is tested after the pattern matches; if it is false, matching continues with the next arm.
- Coverage is still checked: a constructor that no arm handles is refused by Reach (`RE0074`) where the match is evaluated on a value that could take it.
  If every arm that could apply has a guard, nothing would match when the guards are false, so Verum refuses the match unless a later arm, such as `_ => ...`, catches those values.
- An arm that can never match, because an earlier arm already matches every value it would, is refused.
  This also catches a lowercase name written where a constructor was meant, when an arm follows it.
  A lowercase constructor from an imported `.rsh` module binds when it has no payload: match it with `_` or a binding after the other arms instead.
  At the top of an arm, a lowercase name with a payload (`ok(v)`) is still that constructor.
- A tuple pattern must have the value's length; Reach refuses one that does not.

A match with nested patterns, literals or guards lowers to one function per arm, on the arm's line, and a dispatch on the line of the closing `}`: a tree of `.match` calls and comparisons that tests the patterns in order and calls the first arm that matches.
Errors about which values no arm covers point at that closing line.

### Checked annotations and refinement types

A parameter annotation `n: UInt` is checked at every call, and a result annotation `-> UInt` on every return.
A refinement type adds a condition that the verifier must prove:

```verum
type Positive = { n: UInt | n > 0 }

fn pred(n: Positive) -> UInt = n - 1

fn clamp(v: UInt, hi: UInt) -> { r: UInt | r <= hi } =
  if v > hi { hi } else { v }
```

Every call to `pred` must be proved to pass a positive number, and every return from `clamp` must be proved to be at most `hi`.
A program that cannot prove it fails verification at the call or the return.

Refinements are allowed only in function parameters, function results and type aliases used there.
Reach *assumes* a refinement that appears inside an interface, a function type or a constructor payload, rather than proving it.
So Verum refuses refinements in those positions.
In those positions a type that Verum cannot see, one bound by `let` or imported, counts as possibly refined and is refused too.
An alias, `type Local = Imported`, does not help: write the whole type out again with `type`.
So declare a data type in the file whose `participant` or `api` uses it, and share functions between files instead.
Reach neither assumes nor proves a refinement of an array's elements or a map's entries, so `array` and `Map.new` refuse one too.
They may only be called directly, as in `array(T, [a, b])` and `Map.new(T)`: under another name, Verum would not see their type.
As a value, a refinement type may only be written where it is proved: in `is(v, T)`, and in `Maybe(T).Some(v)` or `Either(T, U).Left(v)`.
To constrain a value that a participant supplies, `check` it where it is received.

### Sharing code between files

To share Verum code, mark it `pub` and import it, as `examples/sale-verum` does with `terms.verum`:

```verum
import "terms.verum" (BPS, partOf)
```

A `.verum` file without a protocol can be compiled on its own, which verifies its functions.
Refinement types on a `pub fn` are proved in every program that calls it.

## Protocols

```verum
protocol main {
  setOptions({ connectors: [ETH] })
  participant Alice { wager: UInt, deadline: UInt }
  participant Bob { acceptWager: (UInt) -> () }
  api Buyer by anyone { deposit: () -> () }

  at Alice { let wager = reveal(interact.wager) }
  Alice publishes wager paying wager { ... }
  ...
}
```

Declarations (`participant`, `api`, `view`, `events`, `setOptions`) come first, and the compiler inserts `init()` after them.
After them come the steps:

- `at P { ... }` runs local code for one participant (Reach's `P.only`).
  `reveal(e)` makes a private value public (Reach's `declassify`).
  `check(c)` in an `at` block is enforced by the honest participant's frontend.
- `each [P, Q] { ... }` runs local code for several participants.
- `P publishes x` or `P publishes (x, y)` publishes values.
  The clauses come in this order, and each is optional:
  - `checking { check(...) }` is enforced by the contract as well as assumed of an honest publisher (Reach's `.check`).
  - `paying e` pays into the contract.
  - `within t else h` gives a time limit and its handler, where `t` is a time argument such as `absoluteTime(deadline)` and `h` is an expression such as `closeTo(Bob, informTimeout)`.
    The handler can also be a block of steps, which ends the program, as `closeTo` does:

    ```verum
    Bob pays wager within absoluteTime(deadline) else {
      each [Alice, Bob] { interact.informTimeout() }
      Alice publishes () {
        transfer balance() to Alice
      }
    } {
      transfer balance() to Bob       // Bob paid in time
    }
    ```

    The block starts and ends in step mode, like a protocol body; Verum inserts its `commit()`s and the final `exit()`.
    It cannot continue a loop with `next`.
    Unlike consensus and `at` blocks, it is a scope: names bound in it are not visible after it, and the value the timed-out step would have published is not available in it.
    An empty block, `else { }`, ends the program at once; verification then fails if funds would remain in the contract.
- `P pays e` pays without publishing.
- **A participant is whichever account takes its first step.**
  The one who publishes first deploys the contract; any other participant's first `publishes` or `pays` is open to every account, and binds the participant to the sender.
  To decide in advance who it is, publish its address and write `P.set(addr)` in a consensus block before its first step:

  ```verum
  Seller publishes (price, arbiter) {
    Arbiter.set(arbiter)      // only this account can take Arbiter's steps
  }
  ```

  Without it, in a contract that holds money, the Buyer or the Seller could act as the Arbiter and decide for itself.
  See [the guarantees](##guide-verum-guarantees-first-step).
- `call A.f(x, y) allowing rule checking { ... } paying e as k { ... }` waits for an API call.
  `allowing` is only for an `api` declared `by rule`; see [who may call](##guide-verum-allowing).
  Its arguments are bound to `x` and `y`, and `k` returns the call's result, which must happen in the block.

The braces after a step are its **consensus block**, where the contract runs: `transfer e to who`, map updates (`m[k] = v`, `delete m[k]`), view updates and events (below), `if` statements, and `loop` and `reduce`.
The closing brace commits.
A step without a block commits at once.
The compiler inserts `exit()` at the end of the protocol.

Consensus blocks and `at` blocks are *phases, not scopes*: names bound in them stay visible afterwards, as in Reach.
Function, lambda, `if` and `match` bodies are scopes.

### {#guide-verum-allowing} Who may call an `api`

An `api` must say who may call its functions:

```verum
api Customer by anyone { pay: (UInt) -> UInt }
api Owner by Merchant { spend: (UInt) -> UInt }
api Buyer by rule { deposit: () -> (), settle: (Bool) -> () }
```

- **`by P`**: only the participant `P`.
- **`by anyone`**: everyone.
- **`by rule`**: each `call` and `on api` says who, with `allowing`:

  ```verum
  call Buyer.deposit() allowing true paying price as k1 { let buyer = this; k1(()) }
  call Buyer.settle(release) allowing this == buyer as k2 { ... }
  ```

  Use it for an account chosen while the program runs, as here, or for a set of them, as in `allowing isOwner(this)` or `allowing this == first or this == second`.
  `allowing true` says that anyone may call that function.

The compiler turns the rule into a `check`, before those in `checking`, and an `assert` at the start of the block.
So the contract enforces it, and the verifier proves that it does.

- A participant must have published or paid before a call that depends on its address.
- A rule must mention `this`; other conditions belong in `checking`.
- A rule must refuse some account.
  The verifier must find an account that the rule refuses, in some state that reaches the call, whatever the arguments; so `allowing anybody(this)`, where `anybody` is always true, and `allowing this == this` are refused.
  If anyone may call, write `allowing true`.
- The caller chooses the arguments, so a part of the rule that decides on the caller may not read them: `allowing this == Owner or this == who` would let anyone call by passing its own address as `who`.
  A limit on an amount, such as `allowing amount <= balanceOf(this)`, may read them, and is not shown to refuse anyone: any account may call it with 0.
- The rule must still hold at the start of the block, after the call's payment, so a rule about `balance()` can be rejected.
- `by anyone` and `allowing true` are refused if the function has a `check` or `enforce` that decides on the caller, such as `this == Merchant`: write that as the rule.
  A limit on an amount, such as `amount <= held(this)`, is not a rule about the caller.

The compiler cannot tell whether a rule is the right one.
It shows only that some account is refused in some state: `allowing this == leader` still verifies if a function open to all sets `leader = this`, and `allowing this == owner or expired` lets everyone in once `expired` is true.

### Loops are folds

```verum
loop (i = 0, total = 0)
  invariant balance() == 0
  while i < rounds {
    let j = i + 1                 // the body starts in consensus
    at Player { let go = reveal(interact.go()) }   // its first step commits
    Player publishes go {
      next (j, j)                 // the new state
    }
  }
```

A `loop` appears in a consensus block.
Its state names are bound after the loop.
The body must end with `next` in its last consensus block.

`reduce` is Reach's `parallelReduce`: a fold whose steps are races between its cases.

```verum
reduce (leader = Seller, highest = reserve, bid = false, open = true)
  invariant balance() == (if bid { highest } else { 0 })
  while open {
    on Alice { let amount = reveal(interact.bid(highest)) }
      publishes amount when amount > highest
      paying amount {
      check(amount > highest, "bid too low")    // required of whoever publishes
      if bid { transfer highest to leader }
      next (Alice, amount, true, true)
    }
    on api Fan.tip(amt) paying amt as k { k(amt); next (...) }
    within absoluteTime(deadline) else Seller publishes () {
      next (leader, highest, bid, false)
    }
  }
```

- **`on P { local } publishes xs when e paying p { ... }`:**
  `P` runs the local block, then races to publish `xs` if `e` holds (`when` defaults to true).
  The block is the consensus step that follows and must end with `next`.
  Write its `check`s first in the block: they are required of whoever publishes, and the verifier must prove that an honest `P` meets them whenever its `when` holds.
  Every racer must have published once before the `reduce`.
  A case with `when` needs the `reduce` to have a time limit: Reach refuses an optional publish that could wait forever.
  The block is one consensus step: it may not contain a `loop` or another `reduce`, and the local block may not contain `at` or `each`.
- **`on api A.f(x) allowing rule checking { ... } paying p as k { ... }`:**
  an API call, as with `call`.
- **`within t else P publishes () { ...; next s }`:**
  after the last case, the time limit of the whole `reduce`.
  When it passes, `P` publishes and the block gives the new state.
  Without a block the state is unchanged; as with Reach's `.timeRemaining`, the `while` condition should then read the time so that the loop ends.

### `fork`: one race

`fork` is Reach's `fork`: its cases race once, the first to publish (or an API call) wins, and its block runs.
Then all cases rejoin, and the protocol continues after the `fork`.

```verum
fork {
  on Alice { let w = reveal(interact.withdraw()) } publishes () when w {
    transfer deposit to Alice
  }
  on Bob publishes () paying bonus {
    transfer bonus to Alice
  }
  on api Fan.tip(amt) paying amt as k {
    k(amt)
    transfer amt to Bob
  }
  within absoluteTime(deadline) else {
    Alice publishes () { transfer balance() to Alice }
  }
}
Alice publishes () { transfer balance() to Alice }
```

- The cases are written as in `reduce`, without `next`.
  A `fork` has at least two cases (one case is a plain `publishes` or `call`), and a participant's cases are next to each other.
  Each case's block is one consensus step, and a scope: the names it binds or publishes are not visible after the `fork`.
  It may not contain a `loop` or a `reduce`; write those after the `fork`.
- `fork` is a step, like `publishes`.
  The `}` closing the `fork` commits, so the next step comes after it.
  In a loop body, a later step's block must end with `next`.
- Because the cases rejoin, every racing participant must have published before the `fork`; Reach refuses otherwise (`RE0066`).
- A case can instead continue with steps and end the program: `on P publishes x { ... } then { steps }`.
  The case's block commits, the steps run, and the program ends, as after a `within t else { ... }` block; the steps see the names the case published or bound.
  A case that ends does not rejoin, so its participant may publish for the first time in it:

  ```verum
  fork {
    on Seller { let c = reveal(interact.cancel()) } publishes () when c { }
    on Buyer publishes () paying price {      // Buyer's first step
    } then {
      at Buyer { let ok = reveal(interact.confirm()) }
      Buyer publishes ok {
        if ok { transfer price to Seller } else { transfer price to Buyer }
      }
    }
    within absoluteTime(deadline) else closeTo(Seller, fn() => ())
  }
  Seller publishes () { }      // after the Seller's case
  ```

  When every case ends, nothing rejoins, and nothing may follow the `fork`.
  `examples/sale-verum` is a complete program like this one, with tests.
  `then` is for `fork` cases only; a `reduce` case returns to the loop with `next`.
- `within t else h`, after the last case, is the time limit, as on `publishes`: `h` is an expression such as `closeTo(...)`, or a block of steps that ends the program.
  A case with `when` needs one.

### Views and events

```verum
view Info { price: UInt, sold: Bool, quote: (UInt) -> UInt }
events Log { listed(UInt), sold(Address, UInt), closed() }
...
Seller publishes price {
  Info.price = price
  Info.quote = fn(n: UInt) => if n > 0 { price } else { 0 }
  Log.listed(price)
}
```

- `view V { f: T, ... }` declares a view, Reach's `View("V", ...)`: values and functions that frontends and other contracts can read, named `V_f` in the contract's ABI.
  `V.f = e` sets a field in a consensus block (Reach's `V.f.set(e)`), and it keeps that value until it is set again.
  A set must be followed by a commit in the same scope to be seen, so a view cannot be set inside a `reduce` case (Reach refuses it, `REP0001`); set it before the `reduce`, or at the start of a `loop` body.
- `f as "name": T`, in a `view` or an `api`, also gives `f` [an exact name](##guide-verum-abi-names) in the contract's ABI.
- `events E { f(T, U), g() }` declares events, Reach's `Events("E", ...)`.
  `E.f(a, b)` emits one in a consensus block.
- Both are declarations, with `participant` and `api`.
  A refinement type in a field is refused, since Reach would assume it rather than prove it.
  Outside a declaration, `view` and `events` are ordinary names.

### {#guide-verum-abi-names} Names that a standard fixes

A field `f` of `view V` has the name `V_f` in the contract's ABI, and a function `f` of `api A` has the name `A_f`.
A standard fixes other names: a contract that calls an ERC-1271 wallet looks for `isValidSignature(bytes32,bytes)`, and finds nothing else.
Write the name after `as`, as a string:

```verum
view Wallet {
  isValidSignature as "isValidSignature": (Bytes(32), BytesDyn) -> Bytes(4)
}
```

- The contract then has both names, `isValidSignature` and `Wallet_isValidSignature`, and they do the same.
  The program, its tests and a JavaScript frontend keep using `Wallet.isValidSignature`.
- Functions can share a name if their arguments differ, which Solidity calls overloading: `add1 as "add": (UInt) -> UInt, add2 as "add": (UInt, UInt) -> UInt`.
- The compiler refuses two functions with the same name and arguments (`RE0131`), and two names whose selectors, the first four bytes of their hashes, happen to be the same (`RETH0004`).
- It also refuses a name that Solidity does not accept or that the contract uses for something else (`RETH0003`), and one that starts with `_reach`.

**Only the name is fixed, and not what the standard says about it.**
The compiler does not know the standard, so check yourself that the arguments and the result have the types that it asks for, and that the function does what it says.
One difference can matter: an `api` function without a result returns a `bool` in the ABI, and not nothing.
Every `api` function can be sent ether, and refuses an amount that it does not expect.

`examples/erc1271-verum` is a whole contract, with a test that calls it through the standard's interface.

## {#guide-verum-remote} Calling other contracts

A program can call a contract that is already deployed, written in Solidity or anything else.
Declare the functions that you need in an `interface`, and give `remote` the address:

```verum
interface Feed { price: () -> UInt }
```

```verum
call Buyer.buy(most) paying most as answer {
  let feed = remote(feedAddress, Feed)
  let price = feed.price()
  enforce(price <= most, "the price is more than the buyer accepts")
  transfer price to Seller
  transfer most - price to this
  answer(price)
}
```

- **The verifier knows nothing about the answer**, so state what you need with `enforce`.
  Without it, this program is refused, because the price could be more than the buyer paid.
  `check` does not verify here, because nobody can promise what another contract answers.
  A refinement type in the interface is refused.
- **The other contract is trusted.**
  Your proofs hold whatever it answers, but nothing shows that the answer is right.
  `vr_assumptions` in `verify.json` lists each call.
- **If the call fails, the whole step reverts.**
  So a contract that always fails can block every step that calls it.
- **The other contract cannot start a step of yours during the call.**
  Your contract refuses that when it runs.
  It can read your views, which show the state from before the step.

Two things need [an imported `.rsh` module](##guide-verum):

- a call that sends ether or tokens, because Verum refuses `.pay`;
- deploying a contract, because `new` is reserved.
  [The interop guide](##guide-verified-solidity-interop) shows how to deploy one, and how its Solidity is checked.

`examples/price-feed-verum` is the whole program, with tests of feeds that fail, ask too much or call back.

## {#guide-verum-evm} Parts of Ethereum that solc does not have

The emitted Solidity is for solc 0.8.26 and `paris`, which know nothing of later precompiles and opcodes.
`Contract.evmRead` lets a program read with them all the same.
Declare what to read before the protocol, by its address if it is a precompile or a system contract:

```verum
// P256VERIFY (EIP-7951): the hash, the signature (r, s) and the public key (x, y)
let p256 = Contract.evmRead({
  address: 0x100,
  takes: [Bytes(32), UInt, UInt, UInt, UInt],
  gives: Maybe(UInt),
  example: [[
    Bytes.fromHex("0x2cf24dba5fb0a30e26e83b2ac5b9e29e1b161e5c1fa7425e73043362938b9824"),
    0x4b5170c4e83f681423767325b6b3848d77233a841e9db4034f835b570f332949,
    0x1d2dfcdfe4e25342eacbd77d58123544cbcf8f4a7b9c9440f04a925e694093b0,
    0x9255df40d4eaa960ea7f60463bff711b41936f62dd88cccbb16b989d8f1e7ff0,
    0xc4ad8e6a11c4dfb8b30efc32e50e1878857d7b1a5475bf5d5dc6af5372ea1ef0
  ], Maybe(UInt).Some(1)]
})
```

For an opcode, bring a few bytes of EVM code:

```verum
// CLZ (EIP-7939): the number of leading zero bits
let clz = Contract.evmRead({
  code: "0x6000351e60005260206000f3",
  takes: [UInt],
  gives: UInt,
  example: [[1], 255]
})
```

Then use it as a function, in a step:

```verum
let zeros = clz(x)
enforce(zeros <= 256, "not a count of bits")
```

- **The verifier knows nothing about the answer**, so state what you need.
  Use `enforce`, or a `match` that handles every answer.
  `check` does not verify here, because it promises that an honest caller passes, and nobody can promise that about an answer.
  In the same way, a caller cannot be promised that a signature is valid.
- **A read changes nothing.**
  If it fails, for example because there is too little gas, the whole step reverts.
  Only with `gives: Maybe(T)` can there be no answer, `None`, which is how P256VERIFY says that a signature is not valid.
- **The constructor runs the example.**
  Where the feature is missing, the contract cannot be deployed.
  So choose an example that would fail there.
- **An example can use the block that deploys the contract.**
  The contracts for beacon roots (EIP-4788) and block hashes (EIP-2935) forget old blocks, so do not name one in their examples.
  Write `[["block.timestamp"]]` for beacon roots, and `[["block.number - 1"], "blockhash(block.number - 1)"]` for block hashes.
  [The reference](##evm-read-deploy) says why the second one needs its answer, and why a step should refuse a hash of zero.
- **It only reads.**
  Opcodes that write, send ether or create contracts are refused, and so are `GAS`, `BALANCE` and `SELFBALANCE`, with which others could choose the answer.
  An opcode that the compiler does not know is allowed, so you can try one from an experimental version of Ethereum; `vr_assumptions` in `verify.json` names it, because checking it is then up to you.
- **It works in a step on Ethereum only**, and not in `at`, `checking` or a view.

`examples/evm-features-verum` has tested declarations to copy, for P-256 signatures, `CLZ`, `BLOBHASH`, beacon roots and block hashes.
[Reading with EVM code](##evm-read-code) lists what is refused, and [What Verum guarantees](##guide-verum-guarantees-evm) says what stays trusted.

## What Verum refuses, and why

Each of these is error `RP0014`, raised before evaluation or verification:

| Construct | Why |
|---|---|
| reassignment, `var`, `+=` | values are immutable; thread state with `loop ... next` |
| shadowing a name | one name means one thing in a scope |
| a function that calls itself | recursion is not part of the language |
| `commit`, `exit`, `init` | inserted from the protocol's structure |
| `assume`, `fail()` | write `check`, which is enforced |
| compiling with verification disabled | a Verum program is always verified; the compiler stops before it emits anything (this is not an `RP0014`) |
| `setOptions({ verifyArithmetic: ... })`, `setOptions` anywhere but a protocol declaration | arithmetic is always verified |
| `.publish`, `.pay`, `.only`, `.timeout` and the other step builders | write steps with Verum's step syntax |
| a user function applied in a type, such as `x: T(1)` | only built-in types take arguments, so no user code runs while a type is evaluated |
| `Refine(...)`, `Fun(...)` | write `{ x: T \| c }` and `(T) -> R` |
| redefining `reveal` | it is built in |
| a decimal number with a leading `0` | JavaScript would read `010` as 8 |
| `allowing`, `paying`, `within`, `checking`, `invariant`, `as`, `when`, `then` as names | a line starting with one continues the line before |
| a refinement in an interface, function type or payload | Reach would assume it, not prove it |
| a refinement in the type of `array` or `Map.new`, or under another name (`let P = Positive`) | it would not be proved |
| `array` or `Map` as a value (`let arr = array`) | a refinement in its type would not be noticed |
| a spread after a field in a record (`{ a: 7, ..r }`) | `r.a` would replace the 7 |
| a spread after a field in an interface, participant, `api` or `view`, if it has a field of that name or is one that Verum cannot see, such as an import | it would replace the field |
| a name written twice in a record, a pattern, a record type, or the fields of an interface, participant, `api`, `view` or `events` | only one of them would count |
| `\` in a string | Reach has no escapes: it would keep the backslash |
| unary minus, float literals | numbers are unsigned integers |
| `&`, `^`, `<<`, `&&`, `!`, `?:` | use `and`, `or`, `not`, `if` |
| `a < b < c` | comparisons do not chain |
| `==` or `!=` between values of different types | Reach would find them unequal; the type error is reported where they meet (`RE0088`) |
| a constructor starting with a lowercase letter | in a pattern, a lowercase name binds a value |
| a match on numbers without a last arm for the other values, or on a `Bool` without both | no arm would match the values left out |
| string patterns | compare in a guard |
| a match whose last applicable arms all have guards | nothing would match when the guards are false; end it with `_ => ...` |
| steps inside a branch or a function | protocol steps belong in the protocol or a loop body |
| an `api` without `by` | the program would not say who may call it |
| `by P` or a rule about `P` before `P` has acted | the address of `P` is not known yet |
| an `api` declared `by rule` with a function without `allowing`, or `allowing` on one declared otherwise | each function has one rule, said in one place |
| `allowing` after `publishes` or `pays` | only the participant can act there |
| `by anyone` or `allowing true` on a function that checks who the caller is | it is not true that anyone may call |
| an `allowing` rule that decides on the caller with an argument of the call, such as `this == who` | the caller chooses the arguments, so anyone could call |
| an `api` as a value (`let B = A`, or `serve(A)` with a function from a `.rsh` file) | its rule about who may call would be lost |
| `within` on `call` | Reach's `call` has no time limit |
| `next` in a timeout block | a timeout block ends the program |
| `within` on a `reduce` case, or `checking` on an `on P` case | the time limit belongs to the whole `reduce`; write a case's `check`s first in its block |
| `when` as a name, including a record or interface field | a line starting with `when` continues the line before |
| `loop` or `reduce` inside a `reduce` case or time limit | one race is one consensus step |
| names containing `$`, JavaScript reserved words | reserved for the compiler |

A `{` directly after the condition of `if`, the state of `while`, a `match` subject, or the participant of a step opens a block.
To write a constructor record there, put it in parentheses: `if s == (Busy { n: 1 }) { ... }`.

Importing a `.rsh` module is an escape hatch: its code is Reach, so none of these refusals apply inside it.

### {#guide-verum-only} Only Verum: `--verum-only`

With `--verum-only`, the compiler refuses a program that is not made of `.verum` files only (@{seclink("RP0015")}):

```cmd
$ verumc --sol --verum-only index.verum
```

It looks at the program, at everything that is imported, directly or not, and at the files of packages.
Verum's rules then hold for the whole program, and not only for the file you are reading.

It does not look at the standard library, which is part of the compiler, or at Solidity that the program deploys with `ContractCode`.
The program can still be wrong: see @{seclink("guide-verum-guarantees")}.

`verify.json` does not record the option, because it does not have to.
A program is only Verum if the path of every `source`, `import` and `package` in `vr_inputs` ends in `.verum`.

## Reading errors and counterexamples

The lowering keeps every construct on the line where it was written.
Compiler errors, verification failures and their counterexamples therefore name the `.verum` file and line.
Columns may differ.
`verumc --diagnostics FILE` also writes the errors as JSON (@{seclink("guide-diagnostics")}).

"Verified" does not cover everything: the verifier does not know who should be allowed to act unless you say so.
See @{seclink("guide-verum-guarantees")}.

## Editor support

The VS Code extension in `vsce/` recognizes `.verum` files, highlights them, and marks syntax errors as you type, without running the compiler.
Contextual words (`at`, `on`, `to`, `view`, `within` and the rest) are highlighted as keywords only where they act as keywords; elsewhere they are names.
This first highlighting is a pattern match, not a parse, so a contextual word used as a name can still be colored as a keyword in unusual places: next to a clause keyword (`paying within within else`), or as a lowercase constructor (`then { a: 1 }`).
A keyword member such as `reduce` is colored as a name after `.` on the same line, but as a keyword when it starts the next line.
The extension then corrects these with semantic highlighting, which also colors each name by what it is: a type, a constructor, a participant, a parameter, a field, an event, a function, an imported module or a built-in.
It works in a half-typed file, and colors an imported name as what the other file declares.
It shows only if the color theme supports it, as VS Code's own themes do; otherwise set `editor.semanticHighlighting.enabled` to `true`.
How different the colors are is up to the theme.
The syntax check uses a parser generated from `hs/grammar/Verum.g4`, the grammar that CI checks against the compiler's parser on the test corpus.
It shows the first syntax error only, because the errors after it are mostly consequences of the first.
Type errors, refusals and verification failures still come from the compiler.
The editor checks the grammar, not the rules the compiler checks after reading the syntax, so it accepts a few programs the compiler refuses: a reserved word used as a name, an argument to a type that takes none, `Name { ... }` when `Name` is not a declared constructor, and `setOptions(...)` anywhere but among a protocol's declarations.
A file nested very deeply (brackets more than 200 deep, or an `if` more than 16 deep when there is an error) is left to the compiler, with a warning.

The extension also completes code.
It offers the keywords and snippets that fit where the cursor is: top-level items, a protocol's declarations, steps, the cases of a `fork` or `reduce`, clause keywords after a step (`checking`, `paying`, `within`), and patterns in a `match` arm.
It offers the names in scope there, following the scoping rules above, with the built-in functions that apply: `reveal` and `interact` in `at` blocks, `balance()` and `enforce` in consensus blocks.
After `at` and `on` it offers participants, after `call` the APIs, and where a type is written the types.
After `.` it offers the fields of `interact` for the participant whose block it is, the members of an API, view or events declaration, of `Array`, `Map`, `Set` and `UInt`, and the exports of a module imported with `import "file" as M`.
Completion reads tokens, not a parse, so it works in a half-typed file; it never refuses anything, and it can offer a name the compiler would then reject.
It does not infer types, so after a value's `.` (`xs.`) it offers nothing.

Signature help shows the parameters of the call you are writing, with the current one highlighted.
In VS Code it opens when you type `(` or `,`, or with **Trigger Parameter Hints**.
It covers functions, constructors, functions passed as parameters, functions of `interact`, APIs, views and events, the function that returns an API call's result, built-in functions, and what a file imports.
In `x |> f(y)`, which is `f(x, y)`, the highlight starts at the second parameter.
Where a call can mean several functions, such as `Map.new` or a field of `interact` in `each [P, Q]`, it lists each one.
Like completion, it does not infer types, so it shows nothing for a member of a value (`xs.map(`).

Hovering over a word describes it: what a keyword or built-in function does, or the source that declares a name, such as a function's signature, a type, a participant's interface, or the `let` that binds a value.
It works for the members listed above too; those of `Array`, `Map` and `Set` show the Reach reference, in Reach syntax.
Hover reads the same tokens as completion, so it shows a `let`'s definition rather than its type, and nothing for a member of a value (`xs.length`).

Go to definition takes you from a name to its declaration: a `let`, function, parameter, type, constructor, participant, or a field of `interact`, an API, a view or an events declaration.
In `each [P, Q]`, a field of `interact` can lead to each participant's declaration.
A name from an imported `.verum` or `.rsh` file leads into that file, and the file name in an `import` opens it.
Built-in names have no definition to go to, and neither does a member of a value.

Find references lists the places that use a declaration, the reverse of go to definition.
For a `pub` name it searches every `.verum` file in the open folders, except in `node_modules` and hidden folders.
It does not find uses that depend on a value's type, such as a record's field in `r.f`, or uses inside `.rsh` files.

Rename symbol changes a name at its declaration and at every use that find references finds, in the same files.
In a record `{ amount }` it changes the value and keeps the field, so renaming `amount` to `bid` writes `{ amount: bid }`.
It changes nothing, and says why, when the result could be wrong: the new name is reserved, built in, or already declared where the two would meet; a file it would edit has a syntax error; or some uses cannot be found, as for a field of a record type.
It does not change `.rsh` files that import the program, or JavaScript.
A frontend uses the names of participants, constructors, and the fields of `interact`, APIs, views and events, so after renaming one of these, update the frontend too.

The outline lists a program's declarations as a tree: imports, `let`s, functions, types with their constructors or fields, and each participant, API, view and events declaration with its fields.
Under the protocol it also lists the steps in order: `at` and `each` blocks, what is published or paid, API calls, loops, and the cases and time limit of a `fork` or `reduce`.
In VS Code it is the Outline view, the breadcrumbs above the editor, and **Go to Symbol in Editor**.
Names bound inside an expression's parentheses, as in a function passed to `Array.map`, are not listed.

Code folding follows the program's structure.
A block or any other bracketed group folds, and so does a declaration, step, case or `match` arm that goes on over several lines, such as a `publishes` with its clauses or a pipeline.
Imports in a row fold together, and so do comment lines in a row.
To fold a section of your own, put it between `// #region Name` and `// #endregion`.
A block that is not closed yet does not fold.

Formatting sets a program's indentation, the spaces between its tokens, and its blank lines, in the style of the programs in `examples/verum`.
In VS Code, use **Format Document** or **Format Selection**, or set `editor.formatOnSave`.
It only changes whitespace, and never adds or removes a line break in code, because a newline can separate two items; so it does not wrap or join long lines.
Two or more blank lines become one, and comments that end consecutive lines in the same column stay lined up.
It indents by two spaces unless your editor's settings for Verum, or what it detects in the file, say otherwise.
It changes nothing in a file with a syntax error.

Code actions correct a mistake for you.
In VS Code, put the cursor on it and use the light bulb or **Quick Fix**.
They cover mistakes the compiler refuses and that have one correction:

- JavaScript's spellings: `&&`, `||`, `!`, `===`, `!==`, `c ? a : b`, `const`, `var`, `function`, text in single quotes and `/* */` comments.
- `assume` and `fail()`, which become `check`; `commit()` and `exit()`, which the compiler inserts itself; a chain such as `a < b < c`; a number such as `010`; and a missing first line.
- A `match` that leaves out constructors of a type declared in the same file, or of a `Bool`, `Maybe` or `Either`, or that matches numbers without an arm for the rest.
  With the cursor on `match`, the action adds the missing arms, each with the body `TODO` for you to replace.
  `TODO` is not a name, so the compiler refuses the program where a value could reach that arm.

Some of these, such as `assume` or a missing arm, are not syntax errors, so the editor does not underline them.

Inlay hints show, in the text, what a program says elsewhere:

- The type of a name bound without one: an API call's arguments, what `interact` gives, what a constructor holds in a `match` arm, the state of a `loop` or `reduce`, and a `let` such as `let used: Used = use(item)`, where `: Used` is the hint.
- The parameter that a literal argument is for, as in `average(a: 2, b: 6)`, for functions declared in Verum or imported.

They are not part of the program, and types are not inferred, so many names have none: for example, one whose value is an `if`, or a function without a declared result.
A refinement type is not shown.
To turn them off in VS Code, set `editor.inlayHints.enabled` to `off`, for Verum alone inside `"[reach-verum]"`.

The language server also runs outside VS Code: started with `node server/out/server.js --stdio`, it serves any client that speaks the Language Server Protocol.

## Roadmap

- Lowering straight into the evaluator instead of `.rsh` text.

Until then, anything Verum does not cover can be written in an `.rsh` module and imported.
