<!-- Made by scripts/make-agent-docs.py from the documentation. Do not edit. -->

# Verum, for an AI agent

Verum (`.verum`) is a small functional language for smart contracts. Its compiler, `verumc --sol`, writes Solidity only if it proves every claim of the program.

**Verified does not mean safe.** The compiler proves the claims of the program, and arithmetic, balances and invariants.
It does not cover front-running, block time, recipients that refuse a payment, whether money can ever leave, or whether the right accounts may act.
Every contract still needs tests and a review. Do not hold real assets on mainnet with this yet.

# How to work

This page is for an AI agent that writes [Verum](https://github.com/KBryan/verified-solidity/blob/main/docs/src/guide/verum/index.md), and for people who set one up.
[One file](https://kbryan.github.io/verified-solidity/verum-context.md) has this page, the [reference](https://github.com/KBryan/verified-solidity/blob/main/docs/src/guide/verum-reference/index.md), the error index and three examples.
[A skill](https://github.com/KBryan/verified-solidity/tree/main/agent-skills/verum) has the same file, with instructions for the agent and a script that lists what a person must review.
For Claude Code, copy its folder to `.claude/skills/verum` in your project.

## The cycle

1. Write the requirement as `check`, `assert`, `invariant` and `unknowable` before the steps that must satisfy it.
1. Compile:

   ```cmd
   $ verumc --sol --no-smt-cache --verum-only -o out --diagnostics out.json index.verum
   ```

1. Read `outcome` in `out.json`, not only the exit status.
   - `success`: go to the last step.
   - `rejected`: go to the line in `source`.
     Compare `obligation` with `counterexample`, and find the reason the program allows those values.
   - `undecided`: the claim may be true.
     Make it easier to prove; do not delete it.
   - `environment_error` or `internal_error`: stop and report it.
     Changing the program will not help.
1. Fix the first diagnostic and compile again, since later ones are often consequences of it.
1. Test the emitted contract for what the verifier does not prove.

The fields are described in [Compiler diagnostics as JSON](https://github.com/KBryan/verified-solidity/blob/main/docs/src/guide/compiler-diagnostics/index.md).

## Rules

- Never delete or weaken an `assert`, `invariant`, refinement or `unknowable` to make a program compile.
  If one is wrong, say so and explain why.
- Do not import an `.rsh` module to get around a refusal, and do not drop `--verum-only`, which refuses such an import.
- Prefer `check` where a value is received.
  It refuses the call when it runs, and the proofs can rely on it afterwards.
- Treat `suggestion` as general advice.
  The obligation and the counterexample are the evidence.
- Do not report a contract as safe because it verified.
  Say what was proved, and what was not.

## Before you finish

The verifier will not notice if these are missing or wrong:

- Who may call each `api`?
  Declare it `by P`, or `by rule` with `allowing this == ...` on each function.
  Never write `by anyone` or `allowing true` only to make the program compile.
- Who takes each participant's first step?
  Anyone can, except for the one who deploys, unless a step before it writes `P.set(addr)`.
- Can each participant stop responding?
  Add `within ... else ...`.
- Can everyone who is owed money get it?
- Does a payment to one account block the others if that account refuses it?
  Let each collect their own, as in `examples/verum/14-pull-auction`.
- Is each secret committed to before it matters, with an `unknowable`?

[What Verum guarantees](https://github.com/KBryan/verified-solidity/blob/main/docs/src/guide/verum-guarantees/index.md) explains why.

## Patterns that verify

| Error | Usual fix |
|---|---|
| adding to a total could overflow | `check(amount <= UInt.max - total)` in `checking` |
| `sub wraparound` at `within absoluteTime(deadline)` | `check(deadline <= UInt.max)` when the deadline is published |
| `balance sufficient for transfer` in a loop | `invariant balance() == total`, and `check(amount <= total)` |
| an account could overflow, or is not covered by the balance | state that [the accounts add up](https://github.com/KBryan/verified-solidity/blob/main/docs/src/guide/verified-solidity-programming/index.md) to the total |
| dividing by a number of entries that could be 0 | `invariant Map.count(m, f) == n`, as in `examples/verum/11-village-granary` |
| `mul overflow` at `muldiv(a, b, c)` | `check(b == 0 or a <= UInt.max / b)`: the product must fit, not only the result |
| `sub wraparound` at `relativeTime` or `relativeSecs` | compute the deadline in the step before, `enforce` that the sum fits, and use `absoluteTime` |
| `add overflow` at `thisConsensusTime() + n` | `enforce(thisConsensusTime() <= UInt.max - n)` before it |
| the average or a share overflows | subtract before dividing: `a + (b - a) / 2` |

Complete programs, each with a rejected variant, are in [`examples/verum`](https://github.com/KBryan/verified-solidity/tree/main/examples/verum).

# Reference

This page lists Verum's forms, types and built-in functions in one place.
The [Verum guide](https://github.com/KBryan/verified-solidity/blob/main/docs/src/guide/verum/index.md) explains them, and the [tutorial](https://github.com/KBryan/verified-solidity/blob/main/docs/src/tut/verum/index.md) builds a game with them.
Every type and built-in function listed here is used in `hs/t/y/verum_reference.verum`, which CI compiles and verifies, so each one is known to compile.

## A file

A `.verum` file starts with its version line, then any number of top-level items, separated by newlines or `;`:

```verum
verum 0.1
import "helpers.rsh" (triple)
pub fn ninefold(n: UInt) -> UInt = triple(triple(n))
protocol main { ... }
```

| Item | Meaning |
|---|---|
| `let p = e` | Binds the pattern `p` to the value of `e`. |
| `fn f(a: T, ...) -> R = e` or `fn f(...) -> R { ... }` | A function. Module-level parameters need types; the result type is optional. A block's last expression is its result. |
| `type T = ...` | A type alias, record, refinement or data type; see Types. |
| `interface I { f: T, ..J }` | A named set of fields, included in a participant or another interface with `..I`. An included interface may not replace a field written before it; an imported one comes first. |
| `assert(c)` | A claim checked when the program compiles. |
| `protocol name { ... }` | The contract; see Protocols. |
| `import "file" (a, b)` | Imports names from a `.verum`, `.rsh` or `.rmo` file. |
| `import "file" as M` | Imports a whole module, used as `M.a`. |
| `pub let`, `pub fn`, `pub type`, `pub interface` | Exports the item, so other files can import it. |

## Types

Types are written in function parameters and results, in `type` declarations, in interfaces and in views, events and APIs.

| Type | Values |
|---|---|
| `UInt` | Unsigned integers up to `UInt.max`, the network's word size. |
| `UInt256` | 256-bit unsigned integers, written `UInt256(7)`. |
| `Bool` | `true` and `false`. |
| `Address` | An account, such as a participant (`Alice`) or the caller (`this`). |
| `()` | The unit value, also written `()`. Reach's `Null`. |
| `Bytes(n)` | Byte strings of length `n`, such as `"hello"` for `Bytes(5)`. |
| `Digest` | The result of `digest`. |
| `Array(T, n)` | Arrays of `n` values of type `T`, built with `array(T, [a, b, c])`. |
| `(T, U)` | Tuples, written `(a, b)` or `[a, b]`. |
| `{ f: T, g: U }` | Records, written `{ f: a, g: b }`. |
| `(T, U) -> R` | Functions. |
| `Maybe(T)` | Written `Maybe(T).Some(x)` or `Maybe(T).None()`, and matched with `Some(x)` and `None`. |
| `Either(T, U)` | Written `Either(T, U).Left(x)` or `Either(T, U).Right(y)`, and matched with `Left(x)` and `Right(y)`. |
| `{ x: T \| c }` | A refinement: the values of `T` for which `c` holds. Allowed only in function parameters, function results, `is(v, T)`, a `Maybe` or `Either` that is given a value, and aliases used there; each use is a proof obligation. |

A `type` declaration names a type, or declares a data type with constructors:

```verum
type Amount = UInt
type Account = { owner: Address, balance: UInt }
type Positive = { n: UInt | n > 0 }
type Shape = | Dot | Circle { r: UInt } | Square(UInt)
```

A constructor has no payload (`Dot`), a record payload (`Circle { r: 2 }`) or a single value (`Square(3)`), and its name starts with a capital letter.
Reach's other built-in types (`BytesDyn`, `StringDyn`, `Token`, `Contract`, `Object`, `Struct`, `Tuple` and `Data`) can be named too; only built-in types take arguments.

## Expressions

| Form | Meaning |
|---|---|
| `x`, `M.x`, `e.f`, `e[i]`, `f(a, b)` | A name, a member, an index, a call. After `.` a keyword is a member name too (`xs.reduce`); the members Verum refuses, such as `.publish` or `.import`, stay refused. |
| `0`, `1_000`, `0xff_ff`, `"text"`, `true`, `()` | Literals. |
| `(a, b)`, `{ f: a, g }`, `{ ..r, f: a }` | A tuple, a record (`g` is short for `g: g`), and a copy of `r` with `f` changed. Spreads come before the fields written by name. |
| `fn(a) => e`, `fn(a: T) { ... }`, `fn(_) => e` | Lambdas. `_` ignores an argument. |
| `if c { a } else { b }` | A conditional expression. `else if` chains. |
| `match e { p => a ... }` | A match; see Patterns. |
| `x \|> f(a)` | `f(x, a)`: the piped value is the first argument. |
| `C { f: a }`, `C(a)`, `C` | A constructor of a data type. |

The operators, from the loosest binding to the tightest:

| Operators | Notes |
|---|---|
| `\|>` | Pipeline. |
| `or` | |
| `and` | |
| `not` | |
| `==`, `!=`, `<`, `<=`, `>`, `>=` | Do not chain. `==` and `!=` need both sides to have the same type. |
| `+`, `-` | Checked for overflow and underflow. |
| `*`, `/`, `%` | Checked for overflow and division by zero. `/` truncates. |

There is no unary minus, and no bitwise operator.

## Patterns

| Pattern | Matches | Where |
|---|---|---|
| `x` | Anything, and binds it to `x`. | Everywhere. At the top of a `match` arm, see the [guide](https://github.com/KBryan/verified-solidity/blob/main/docs/src/guide/verum/index.md). |
| `_` | Anything, and ignores it. | Everywhere. |
| `(p, q)` | A tuple of that length. | `let` and `match`. |
| `{ a, b }` | A record, binding its fields `a` and `b`. | `let`. |
| `C`, `C(p)`, `C { f: p, g }` | A constructor and its payload. | `match`. |
| `0`, `0x10`, `true` | A `UInt` or `Bool` equal to it. | `match`. |
| `p if c` | `p`, when `c` also holds. | `match` arms. |

Function and lambda parameters are names or `_`.

A name that starts with `_` is a participant's secret: it can only be bound and used in that participant's `at` blocks, and the compiler refuses to publish it or bind it at the top level.
Make a public copy with `reveal` (`let salt = reveal(_salt)`) to publish it.

## Protocols

A protocol starts with its declarations, separated by newlines or `;`:

| Declaration | Meaning |
|---|---|
| `setOptions({ connectors: [ETH] })` | Options for the compile, such as the target networks. |
| `participant P { f: T, ..I }` | A participant and its interact interface: values and functions its frontend supplies. |
| `api A by P { f: (T) -> R }` | Functions that only the participant `P` may call, named `A_f` in the contract's ABI. |
| `api A by anyone { ... }` | Functions that everyone may call. |
| `api A by rule { ... }` | Functions that each say who may call, with `allowing`. |
| `view V { f: T }` | Values and functions frontends and other contracts can read, named `V_f`. |
| `f as "name": T`, in an `api` or a `view` | Also gives `f` exactly this name in the contract's ABI, as a standard such as ERC-1271 needs. |
| `events E { f(T, U) }` | Events the contract emits. |

Then come its steps, in order:

| Step | Meaning |
|---|---|
| `at P { ... }` | Local code on `P`'s machine. `reveal(e)` makes a private value public; `check(c)` is a promise of `P`'s honest frontend. |
| `each [P, Q] { ... }` | Local code on each participant's machine. |
| `P publishes x clauses { ... }` | `P` publishes values, written `x`, `(x, y)` or `()`. |
| `P pays e clauses { ... }` | `P` pays without publishing. |
| `call A.f(x, y) clauses as k { ... }` | Waits for a call to API function `A.f`; `k(r)` returns `r` to the caller. Each path through the block calls `k` exactly once: `k(r)` does not end the block, so a second call is refused ([RE0147](https://github.com/KBryan/verified-solidity/blob/main/docs/src/rsh/errors/index.md)). |
| `fork { cases within t else h }` | A race: the first case to happen runs. See the cases below. |
| `unknowable(P, Q(x, y))` | Proves that `P` cannot know `Q`'s private `x` and `y` at this point, assuming that a hash reveals nothing: publish a value that is easy to guess with `makeCommitment`, not `digest`. |

The clauses after `publishes`, `pays` and `call` come in this order, and each is optional:

| Clause | Meaning |
|---|---|
| `allowing c` | Who may call: a condition on `this`, or `true` for anyone. Enforced by the contract, and proved to be. Required on each `call` and `on api` of an `api` declared `by rule`, and refused elsewhere. |
| `checking { check(c, "msg") }` | Enforced by the contract, and assumed of an honest publisher. |
| `paying e` | The publisher or caller pays `e` into the contract. |
| `within t else h` | A time limit `t`, such as `absoluteTime(deadline)`, and what happens after it: an expression such as `closeTo(P, f)`, or a block of steps that ends the program. Not on `call`. |

The braces after a step are its consensus block, where the contract runs:

| Form | Meaning |
|---|---|
| `transfer e to who` | Sends `e` from the contract's balance. |
| `m[k] = v`, `delete m[k]` | Updates a map. |
| `V.f = e` | Sets a view's field. |
| `E.f(a, b)` | Emits an event. |
| `enforce(c, "msg")` | A condition checked when the contract runs. |
| `loop (s = e) invariant c while w { ... }` | Repeats a round of steps while `w` holds; `next e` ends a round with the next state. |
| `reduce (s = e) invariant c while w { cases }` | Repeats a race between cases, with an optional time limit after the last case. |
| `if c { ... } else { ... }`, `let`, `fn` | As elsewhere. |

The cases of a `fork` or a `reduce`:

| Case | Meaning |
|---|---|
| `on P publishes x when c paying e { ... }` | `P` publishes, when `c` holds, paying `e`; `when` and `paying` are optional. |
| `on P { local } publishes x ...` | The same, after local code on `P`'s machine. |
| `on api A.f(x) paying e as k { ... }` | An API call, answered with `k(r)`, exactly once on each path, as in `call`. |
| `... then { steps }` | In a `fork` only: after the case's block, run steps and end the program. |

An `on P` case has no `checking` clause: write its `check`s first in its block.
An `on api` case takes `allowing` and `checking`, as `call` does.
The [guide](https://github.com/KBryan/verified-solidity/blob/main/docs/src/guide/verum/index.md) covers `fork` and `reduce` in full.

The compiler inserts the steps' bookkeeping: `init()` after the declarations, a `commit()` after each consensus block, and `exit()` at the end.

## Keywords

These words are Verum's syntax, and cannot name a value, function, type, parameter or record field:

| Used in | Keywords |
|---|---|
| A file's items | `verum`, `import`, `as`, `pub`, `let`, `fn`, `type`, `interface`, `protocol` |
| Declarations | `participant`, `api`, `setOptions` |
| Steps | `publishes`, `pays`, `call`, `fork`, `loop`, `reduce`, `next`, `transfer`, `delete` |
| Clauses | `allowing`, `checking`, `paying`, `within`, `invariant`, `while`, `when`, `then` |
| Expressions | `if`, `else`, `match`, `and`, `or`, `not`, `true`, `false` |

These words are keywords only where the syntax expects them, and can be used as names elsewhere: `at`, `by`, `each`, `on`, `to`, `view`, `events`; and `anyone` and `rule` after `by`.

These words are not Verum syntax, but the compiler refuses them as names too:

| Words | Why |
|---|---|
| `commit`, `exit`, `init` | The compiler inserts them from the protocol's structure. |
| `assume`, `fail`, `unstrict` | Not part of Verum. Write `check` instead of `assume` or `fail`. |
| `parallelReduce`, `Refine`, `Fun` | Reach's forms. Write `reduce`, `{ x: T \| c }` and `(T) -> R`. |
| `arguments`, `await`, `break`, `case`, `catch`, `class`, `const`, `continue`, `debugger`, `default`, `do`, `enum`, `eval`, `export`, `extends`, `finally`, `for`, `function`, `implements`, `in`, `instanceof`, `new`, `null`, `package`, `private`, `protected`, `public`, `return`, `static`, `super`, `switch`, `throw`, `try`, `typeof`, `undefined`, `var`, `void`, `with`, `yield` | Reserved because Verum is translated to Reach, whose syntax is JavaScript's. |

## Built-in functions

Verum is a front end for Reach, so most built-in functions are Reach's standard library, called as they are in Reach.
These are the ones Verum programs use most:

| Function | Where | Meaning |
|---|---|---|
| `reveal(e)` | `at` blocks | Makes a private value public (Reach's `declassify`). |
| `check(c)`, `check(c, "msg")` | `at` blocks, `checking` | A condition; see the clauses above. |
| `enforce(c, "msg")` | Consensus blocks | A condition checked by the contract. |
| `assert(c)` | Anywhere | A claim the verifier must prove. |
| `interact.f` | `at` and `each` blocks | A value or function from the participant's frontend. |
| `this` | Anywhere | The participant running the code, or the caller in a consensus block. |
| `balance()` | Consensus blocks | The contract's balance. |
| `thisConsensusTime()`, `thisConsensusSecs()` | Consensus blocks | The time of this consensus step: the number of its block, or its timestamp in seconds. Two steps can be in the same block. In a `loop` or `reduce`, a variable that holds the time of an earlier round needs an invariant such as `invariant last <= thisConsensusTime()`. |
| `lastConsensusTime()`, `lastConsensusSecs()` | After the first step | The time of the step before this one. Not in the first step, nor in the invariant of a `loop` or `reduce` in it: there is no step before it. |
| `absoluteTime(t)`, `absoluteSecs(t)` | `within` | A time limit at block `t`, or at timestamp `t`. |
| `relativeTime(n)`, `relativeSecs(n)` | `within` | A time limit `n` blocks or seconds after the last step. This verifies only if that step has shown that the sum fits, as with `enforce(thisConsensusTime() <= UInt.max - n)`. It is often simpler to use `absoluteTime` with a deadline that you computed and checked, as in [the tutorial](https://github.com/KBryan/verified-solidity/blob/main/docs/src/tut/verum/index.md). |
| `closeTo(P, f)` | `within` | Ends the program: any participant of the program can publish, `P` receives the balance, and `f` runs. |
| `makeCommitment(interact, x)` | `at` blocks | Returns a commitment to `x` and a random salt. Needs `..hasRandom` in the interface. |
| `checkCommitment(c, salt, x)` | Consensus blocks | Checks that `salt` and `x` match the commitment `c`. |
| `makeEnum(n)` | Anywhere | Returns a predicate and `n` distinct values: `let (isHand, ROCK, PAPER, SCISSORS) = makeEnum(3)`. |
| `digest(a, b)` | Anywhere | A hash of its arguments, of type `Digest`. |
| `array(T, [a, b])` | Anywhere | An array. |
| `Array.map(xs, f)`, `Array.sum(xs)`, `Array.max(xs)`, `Array.iota(n)`, `Array.reduce(xs, z, f)` | Anywhere | Arrays; written `xs \|> Array.map(f)` in a pipeline. |
| `xs.length`, `xs.includes(x)`, `xs.any(f)`, `xs.all(f)`, `xs.reduce(z, f)` | Anywhere | Array members. `reduce` folds: `xs.reduce(0, fn(acc, x) => acc + x)`. |
| `is(v, T)` | Anywhere | `v`, checked to be a `T`. A refinement in `T` is proved. |
| `fromSome(m, d)`, `isSome(m)`, `isNone(m)` | Anywhere | The value in a `Maybe`, or `d`; whether it has one. |
| `muldiv(a, b, c)` | Anywhere | `a * b / c`. On Ethereum the product must be proved to fit, as for `*`. |
| `sqrt(n)`, `pow(a, b, k)` | Anywhere | The square root, rounded down; `a` to the power `b`, where `b` has at most `k` bits. |
| `Map.new(V)`, `Map.new(K, V)` | Consensus blocks | A map to values of `V`, from addresses or from keys of `K`. |
| `m[k]` | Consensus blocks | The entry for `k`, as a `Maybe`: `fromSome(m[k], 0)`. |
| `Map.size(m)`, `Map.count(m, f)`, `Map.reduce(m, z, f)` | `invariant` | How many entries there are, how many `f` holds for, and a fold over them, such as [a sum](https://github.com/KBryan/verified-solidity/blob/main/docs/src/guide/verified-solidity-programming/index.md). They are not in the contract. |
| `Set.new()`, `s.insert(x)`, `s.member(x)` | Consensus blocks | A set of addresses. |
| `UInt.max` | Anywhere | The largest `UInt`. |

Three more are in programs that CI compiles, but not in that file:

| Form | Where | Meaning |
|---|---|---|
| `paying [0, [n, token]]`, `transfer [0, [n, token]] to who`, `balance(token)` | Clauses and consensus blocks | An amount of ether, here 0, and of an ERC-20 token. A step whose block sends a token and takes none in writes `paying [0, [0, token]]`. See `examples/verum/13-token-vault`. |
| `remote(c, I)` | Consensus blocks | The contract at `c`, a `Contract`, with the functions of the interface `I`: `remote(c, Feed).price()`. The verifier knows nothing about the answers. See [the guide](https://github.com/KBryan/verified-solidity/blob/main/docs/src/guide/verum/index.md) and `examples/price-feed-verum`. |
| `Contract.evmRead({ ... })` | Declared at the top level, called in consensus blocks | A read from a precompile, a system contract or EVM code of your own, on Ethereum. See [the guide](https://github.com/KBryan/verified-solidity/blob/main/docs/src/guide/verum/index.md) and `examples/evm-features-verum`. |

For the rest of the library, see the Reach reference: [computations](https://github.com/KBryan/verified-solidity/blob/main/docs/src/rsh/compute/index.md), [arrays](https://github.com/KBryan/verified-solidity/blob/main/docs/src/rsh/compute/index.md), [local steps](https://github.com/KBryan/verified-solidity/blob/main/docs/src/rsh/local/index.md) and [consensus steps](https://github.com/KBryan/verified-solidity/blob/main/docs/src/rsh/consensus/index.md).
Reach's step builders (`.publish`, `.pay`, `.only`, `.timeout` and the rest), `commit`, `exit`, `init`, `assume`, `fail` and `parallelReduce` are not available, since Verum writes them with its own syntax or refuses them; the guide's section [What Verum refuses, and why](https://github.com/KBryan/verified-solidity/blob/main/docs/src/guide/verum/index.md) lists each one.

### Known gaps

+ Reach has no `max` or `min` on two numbers; write `if a > b { a } else { b }`.
+ `Map.sum` can be called, but not proved; use [a sum that stops at `UInt.max`](https://github.com/KBryan/verified-solidity/blob/main/docs/src/guide/verified-solidity-programming/index.md).
+ There is no unit for ether: write amounts in wei, so 1 ether is `1_000_000_000_000_000_000`.
+ A view cannot be set inside a `reduce` case.
  To show a number that changes, set a view before the `reduce` that reads a `Map`: it always shows the current entry, as `owed` does in `examples/verum/14-pull-auction`.
+ A type that is imported cannot be used in a `participant`, `api`, `view` or `events` declaration; declare it again in that file.

# Error index

### Proofs that fail

| Category | What it means | Usual fix |
|---|---|---|
| `insufficient_balance` | A transfer could exceed the balance | Say in the invariant how the balance relates to your state, or `check` the amount |
| `funds_left_in_contract` | The program can end with money in it | Pay out the rest on every path. Look for rounding |
| `arithmetic_overflow` | `+` or `*` could be too large | `check` the input where it enters |
| `arithmetic_underflow` | `-` could go below zero | `check` that there is enough. Often a real bug |
| `division_by_zero` | The divisor could be 0 | `check` it, or prove it with an invariant |
| `refinement_violation` | A value might not satisfy its type | Handle the other values, or `check` first |
| `invariant_not_established` | An invariant is false when the loop starts | Change the initial state, or the claim |
| `invariant_not_preserved` | An invariant is false after a round | Compare each `next` with what its case did |
| `information_leak` | Someone could know an `unknowable` value | Commit first, and reveal later |
| `honest_requirement` | An honest participant could fail a `check` | Check the same thing in the `at` block. Use `enforce` for what a caller can’t know |
| `assertion` | An `assert` or an `allowing` rule is false | Find out why the program allows it. Don’t delete the claim |
| `stuck_funds` | A warning: money might get stuck | Let anyone trigger the way out |

### Other codes

| Code | Meaning |
|---|---|
| `RP0015` | The program was compiled with `--verum-only`, and it, or a file that it imports, isn't a `.verum` file. Write that code in Verum, or compile without the option and review the file as Reach |
| `RW0006` | Warning: the program uses seconds, and block timestamps are only loosely tied to real time |
| `RW0007` | Warning: money can get stuck |
| `RW0008` | Warning: your Z3 or solc is not the version that the compiler is tested with |
| `RETH0001` | The program uses something that Ethereum can’t have, which the message names, such as a value of the type `Bytes(0)`. An empty string has that type too. Leave the value out |
| `RETH0002` | The contract is too large to deploy on Ethereum. Remove views and events that nobody uses, or merge similar API functions |
| `RE0131` | Two functions have the same name and arguments in the ABI. Change a name that you gave with `as` |
| `RETH0003` | A name given with `as` is one that Solidity doesn’t accept, or that the contract uses for something else |
| `RETH0004` | Two functions have different names and the same selector, the first four bytes of the hash, so a call couldn’t tell them apart. Change one of the names |
| `REP0001` | A view is set where nobody could ever see it, for example inside a `reduce` case |
| `RE0147` | A path calls an API call’s `k` a second time. `k(r)` does not end the block, so the caller would get the last result. Call `k` once on each path, for example in both branches of an `if` |

A program with a syntax or type error gives a message that says what to write instead. [The website](https://kbryan.github.io/verified-solidity/#errors-messages) lists them.

# Examples

Each one verifies, and is tested in the repository.

## Two steps, a secret made public, and a deadline

[`examples/verum/08-escrow/index.verum`](https://github.com/KBryan/verified-solidity/blob/main/examples/verum/08-escrow/index.verum)

```verum
verum 0.1
// A buyer deposits funds. The buyer can authorise payment to the seller
// before the deadline. If payment has not been authorised by the deadline,
// the buyer can recover the deposit.

protocol main {
  setOptions({ connectors: [ETH] })
  participant Buyer {
    seller: Address
    amount: UInt
    deadline: UInt    // a block number
    approve: () -> Bool
  }

  at Buyer { let (seller, amount, deadline) = reveal((interact.seller, interact.amount, interact.deadline)) }
  Buyer publishes (seller, amount, deadline)
    checking { check(deadline <= UInt.max, "the deadline is a block number") }
    paying amount

  at Buyer { let approved = reveal(interact.approve()) }
  Buyer publishes approved
    within absoluteTime(deadline) else closeTo(Buyer, fn() => ()) {
    transfer amount to (if approved { seller } else { Buyer })
  }
}
```

## An endless `reduce`: anyone pays in, and one account takes out

[`examples/verum/merchant-treasury/index.verum`](https://github.com/KBryan/verified-solidity/blob/main/examples/verum/merchant-treasury/index.verum)

```verum
verum 0.1
// A shop treasury. Anyone may pay in; only the merchant may spend, and never
// more than the treasury holds.

protocol main {
  setOptions({ connectors: [ETH] })
  participant Merchant { }
  api Customer by anyone { pay: (UInt) -> UInt }
  api Owner by Merchant { spend: (UInt) -> UInt }

  Merchant publishes () {
    reduce (treasury = 0)
      invariant balance() == treasury, "the treasury is the balance"
      while true {
        on api Customer.pay(amount)
          checking { check(amount <= UInt.max - treasury, "the treasury is full") }
          paying amount
          as k {
          k(treasury + amount)
          next treasury + amount
        }
        on api Owner.spend(amount)
          checking { check(amount <= treasury, "not enough in the treasury") }
          as k {
          assert(this == Merchant, "only the merchant spends")
          transfer amount to Merchant
          k(treasury - amount)
          next treasury - amount
        }
      }
  }
}
```

## A `Map`, a view, a deadline, and payments that nobody can block

[`examples/verum/14-pull-auction/index.verum`](https://github.com/KBryan/verified-solidity/blob/main/examples/verum/14-pull-auction/index.verum)

```verum
verum 0.1
// An auction that nobody can block. A losing bid is not sent back: it is
// recorded, and whoever made it collects it. So a bidder who cannot be paid,
// or a seller who is absent, stops nobody else (compare level 09).

protocol main {
  setOptions({ connectors: [ETH] })
  participant Seller { reserve: UInt, deadline: UInt }
  api Bidder by anyone { bid: (UInt) -> () }
  api Anyone by anyone {
    close: () -> ()
    collect: () -> UInt
  }
  view Auction { owed: (Address) -> UInt }

  at Seller { let (reserve, deadline) = reveal((interact.reserve, interact.deadline)) }
  Seller publishes (reserve, deadline) {
    let credit = Map.new(UInt)
    fn owed(who: Address) -> UInt = fromSome(credit[who], 0)
    Auction.owed = owed

    // The sum of what is owed, for the proof only: see level 13.
    fn addUp(a, b) = if b <= UInt.max and a <= UInt.max - b { a + b } else { UInt.max }

    // `held` is the highest bid, until the auction is closed. `debts` is what
    // is waiting to be collected.
    reduce (leader = Seller, highest = reserve, held = 0, debts = 0, open = true)
      invariant debts < UInt.max and held < UInt.max - debts, "the sum is exact"
      invariant balance() == held + debts, "the contract holds the highest bid and what it owes"
      invariant Map.reduce(credit, 0, addUp) == debts, "what is owed adds up"
      while true {
        on api Bidder.bid(amount)
          checking {
            check(amount > highest, "bid more than the highest bid")
            check(amount < UInt.max - (held + debts), "the bid is too large")
          }
          paying amount
          as k {
          enforce(thisConsensusTime() < deadline, "too late to bid")
          credit[leader] = owed(leader) + held
          k(())
          next (this, amount, amount, debts + held, true)
        }
        // Anyone can close, and the seller is the one who is owed the money.
        on api Anyone.close()
          checking { check(open, "the auction is closed") }
          as k {
          enforce(thisConsensusTime() >= deadline, "too early to close")
          credit[Seller] = owed(Seller) + held
          k(())
          next (leader, highest, 0, debts + held, false)
        }
        on api Anyone.collect() as k {
          let mine = owed(this)
          delete credit[this]
          transfer mine to this
          k(mine)
          next (leader, highest, held, debts - mine, open)
        }
      }
  }
}
```
