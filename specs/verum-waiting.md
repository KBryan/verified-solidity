# Feature: say when a contract may wait forever

Status on 2026-12-24: for the owner's decision.
Nothing here is implemented or supported syntax.

## Problem

A contract can hold money and wait for an account that never acts.
Verum does not notice: it proves that every step that happens is safe, not that a step will happen.
The guarantees guide says so, in ["A participant cannot lock the others out"](../docs/src/guide/verum-guarantees/index.md), and the evaluation found it in three levels ([F5](../research/verum/evaluation/README.md#findings)).

There is a second problem behind it.
**An API `call` cannot have a deadline.**
`within` on `call` is refused, and so is a `fork` with one case.
The way round is a `fork` with a second case that can never run (`on P publishes () when false { ... }`).
A warning alone would ask for something that cannot be written well.

## Recommendation

Build both parts, in this order, each in its own PR.

1. **`within` on `call`.**
2. **A warning, `RW0008`, for each step that may wait forever while money may be held.** `within forever` says that this is meant, and silences it.

It should stay a warning.
A treasury or a shared granary has no natural deadline, so waiting is not always a mistake.

## Part 1: `within` on `call`

```verum
call Buyer.settle(release)
  allowing this == buyer
  within relativeTime(100) else closeTo(Seller, fn() => ())
  as k { ... }
```

- The clause comes where the grammar already has it, so `Verum.g4` does not change.
- `else` takes an expression or a block of steps that ends the program, as after `publishes`.
- It lowers to a Reach `fork` with one API case and a `.timeout`. A `call` without `within` lowers as it does today.

I wrote the lowered form by hand in Reach:

| Question | Result |
|---|---|
| Does it verify? | yes |
| Are names bound in the block visible afterwards, as `call` promises? | yes: `this`, a computed name and the argument were all used in a later `call` |
| Before the deadline, in Foundry | the right caller is accepted, a stranger is refused, and nobody can close early |
| After the deadline, in Foundry | the caller is refused, the participant can close, and the contract holds nothing |
| Algorand | compiles and verifies; not run on a devnet |

`call` in Reach also has a `throwTimeout`.
It needs a `try` around the steps, so the `fork` is the simpler target.

## Part 2: the warning

A **waiting step** is one that needs somebody to act: `P publishes`, `P pays`, `call`, `fork`, `reduce`, and the `P publishes ()` after the `else` of a `reduce`.
It gets a warning when both hold:

- it has no `within`;
- **money may be held**: a payment comes earlier in the text, or anywhere in the same `loop` or `reduce`.

A `loop` or `reduce` with the invariant `balance() == 0` holds nothing between its steps, so it is exempt.

```
warning[RW0008]: this waits for `Seller` with no time limit, and the contract may hold money. If `Seller` never acts, the money stays. Add `within t else ...`, or write `within forever` if that is meant.
```

`within forever` changes nothing in the contract.
It is recognized only when no `else` follows, so a value named `forever` still works: `within forever else ...`.
The `P publishes ()` that ends a `reduce` takes no clauses today; it would accept this one.

### What it would flag

I ran a prototype of the rule over the programs in this repository.
It had no exemption for `balance() == 0`; the last column applies that by hand.

| Programs | Total | Flagged | With the exemption |
|---|---|---|---|
| `examples`, without the `rejected-*` ones | 25 | 15 | 13 |
| `hs/t/y` | 31 | 11 | not counted |
| `research/verum/evidence/limits` | 4 | 4 | 4 |

- **It finds F5 in levels 09 and 12**, at the `P publishes ()` after the deadline: a deadline that only one account can act on is still a wait for that account.
- **It misses F5 in level 08**, because any participant can act on `closeTo`, and that program has only one. The money is that participant's own.
- The two exempt programs are the shop (level 07) and the fee splitter, which pass payments on at once.
- Five flagged examples are open-ended by design and would say `within forever`: levels 10 and 11, the two treasuries, and the test program for `allowing`.
- The others really lack a deadline: the three escrows and the first three steps of the game tutorial. The tutorial adds deadlines in step 4.

### Fixing what it finds

Level 09 can be fixed today, without a new form.
Replacing the seller's time limit by a function that anyone may call after the deadline verifies, with 36 theorems:

```verum
on api Bidder.close()
  allowing true
  checking { check(thisConsensusTime() >= deadline, "not over yet") }
  as c { c(()); next (leader, highest, held, false) }
```

That `reduce` then has no time limit, so it says `within forever`, which is true: it waits until somebody closes it.
I considered exempting a `reduce` that anyone can end, but the text cannot show that reliably.

## Limits

- **It is a warning about the text, not a proof.** A deadline can still be too far away (F6), or lead to a payment that is refused (F4).
- **It can warn when nothing is held**, for example after everything was paid out. The text does not show that.
- **A step that always refuses** is not found: `never-pays-out.verum` is flagged for having no deadline, not for its `check(false)`.
- Steps inside imported `.rsh` modules are not seen.

## Rejected

- **An error instead of a warning.** Half of the examples (13 of 25) would stop compiling, and for a treasury the right answer is `within forever`, so the word would become noise.
- **Ask the verifier to prove `balance() == 0` at each unlimited step.** It is exact about money, and in a trial it rejected a contract that held a deposit while waiting. But a failed claim is an error, not a warning, and this would add a second kind of result to the verifier, which is high-risk code.
- **Insert a deadline automatically.** The compiler cannot know how long is reasonable, or who should be paid.
- **Prove that the money can always leave.** It is the real property, and it needs reasoning about what accounts will do, which Verum's verifier does not have.

## Contract

**Risk:** R3 for part 1, which moves money after a deadline. R1 for part 2, which only warns.

- A program without `within` on `call` and without `within forever` emits the same Solidity as before.
- Every name that `call` keeps visible stays visible when it has `within`.
- After the deadline, the call is refused. Before it, the `else` is refused.
- `allowing` and `checking` hold on a call with `within` as on one without.
- `within forever` never changes the emitted contract.
- The warning never changes the exit status.

## Tests

- Foundry: a `call` with `within`, on time, late, by a stranger, and closed too early; with an expression and with a block after `else`.
- The same on an Algorand devnet.
- A `call` with `within` followed by steps that use its names.
- Goldens: the warning for each kind of waiting step, `within forever` on each, the exemptions, and `forever` as an ordinary name.
- Emitted Solidity of every existing program, compared before and after.
- With the generated check of `allowing` removed for the test, a `call` with `within` is still rejected by the assert.

## Order of work

`allowing` (#108) changes the same lines of `Parser.hs` and `Lower.hs`, so part 1 should start after it merges.

## To decide

1. Both parts, or only `within` on `call`? I recommend both.
2. Is `within forever` the right wording?
3. Should level 09 be changed so that anyone can close the auction? I recommend yes: its limit is the only one of the three in which the locked money belongs to someone else.
