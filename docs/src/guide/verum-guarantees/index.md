# {#guide-verum-guarantees} What Verum guarantees

"Verified" means that specific claims were proved, not that a contract is safe.
This page says which claims Verum always makes, which you must state yourself, and which are outside the verifier.

## {#guide-verum-guarantees-not} Verified does not mean authorized

This treasury verifies:

```verum
api Owner by anyone { spend: (UInt) -> UInt }
...
on api Owner.spend(amount)
  checking { check(amount <= treasury, "not enough") }
  as k {
  transfer amount to this
  k(treasury - amount)
  next treasury - amount
}
```

Anyone can empty it.
`Owner` is only the name of an interface; `by anyone` says who may call it, and that is the mistake.
The verifier proves that the money is there, not that the right account receives it.

So every `api` must say who may call it, and one that does not is refused:

```verum
api Owner by Merchant { spend: (UInt) -> UInt }
```

- The contract refuses every other caller, and the verifier must prove that it does.
- For a set of accounts, or one chosen while the program runs, write `by rule`, and `allowing this == ...` on each function.
  See [who may call](##guide-verum-allowing).

The compiler cannot tell whether you named the right account, so review these lines first.
`by anyone` and `allowing true` are the ones to look for.

They are refused on a function with a `check` or `enforce` that decides on the caller, such as `check(this == Merchant)`.
That test reads the text of the condition in the call itself: it does not see one hidden in a function or a `let`.

### {#guide-verum-guarantees-first-step} A participant is whoever takes its first step

This escrow verifies, and either party can take the money:

```verum
Buyer pays price
at Arbiter { let decision = reveal(interact.decide(price)) }
Arbiter publishes decision { ... }   // any account can be the Arbiter
```

`participant Arbiter` names a role, not an account.
The first to publish as the Arbiter becomes it, so the Buyer can refund itself, or the Seller can release the payment to itself.
The verifier cannot notice: it proves what the Arbiter may decide, not who the Arbiter is.
Only the participant who publishes first is fixed, as the account that deploys.

Publish the account, and bind the participant to it before its first step:

```verum
Seller publishes (price, arbiter) {
  Arbiter.set(arbiter)
}
```

The contract then refuses every other sender.
[`examples/arbiter-escrow-verum`](https://github.com/KBryan/verified-solidity/tree/main/examples/arbiter-escrow-verum) does this, and its tests try each party as the Arbiter.
Leave a first step open only when anyone may take the role, such as a buyer in an open sale.

## {#guide-verum-guarantees-matrix} The guarantees

| Property | Verum | How it is established |
|---|---|---|
| Arithmetic does not overflow, wrap or divide by zero | always; cannot be turned off | proved |
| A transfer never exceeds the balance | always | proved |
| No funds are left when the program ends | always; says nothing about a program that never ends | proved |
| Loop invariants hold | always | proved |
| Refinement types hold | wherever a value is given a refined type | proved |
| Every case of a data type is handled | always | compiler check |
| Each step on chain finishes | always: every iteration of a `loop` or `reduce` includes a publication | compiler check |
| Steps happen in the protocol's order | always | generated code checks it at run time |
| No step starts while another runs | always | generated code refuses it at run time |
| Values from callers satisfy `check` | when you write `check` | run-time check; the proofs may then rely on it |
| Every `api` says who may call it | always | compiler check; whether it is the right account is yours to review |
| Nobody else can call it | always | checked when it runs, and proved to be |
| A participant is the account you meant | **only if you write** `P.set(addr)` before its first step, or it deploys | checked when it runs; otherwise any account can take its first step, see [above](##guide-verum-guarantees-first-step) |
| A read with `Contract.evmRead` changes nothing, and one that fails reverts the step | always | the EVM refuses it at run time |
| What such a read answers is right | **not proved** | an example is run at deployment; see [below](##guide-verum-guarantees-evm) |
| A secret stays secret until it is published | **only if you write** `unknowable` | proved, assuming the hash is ideal |
| A participant cannot lock the others out | **only if you write** `within` | not checked; the compiler does not ask for a deadline |
| Money can eventually be withdrawn | **not proved** | a [warning](##guide-verum-guarantees-stuck) finds some cases; test it |
| The contract holds only what the program knows of | **no** | see [below](##guide-verum-guarantees-outside) |
| The contract does what you meant | **not checked** | review and test it |

A claim that the solver cannot decide counts as a failure, so it is never accepted.

## {#guide-verum-guarantees-outside} Outside the verifier

- **Whether steps can happen.**
  The verifier proves that every step that happens is safe.
  A contract that never pays anyone verifies if it never ends.
  The compiler [warns](##guide-verum-guarantees-stuck) about some such contracts.
  A transfer to a contract that refuses it reverts the step, so avoid paying others in a step that must succeed.
  A smart-contract wallet can be paid, however much gas it needs.
- **Ether that is forced into the contract.**
  `balance()` is what the program recorded, not what the contract holds.
  The contract refuses ether sent without calling a function, and any call with a misspelled function name, even after the program has ended.
  This is a check when the contract runs, and not a proof.
  Nothing can refuse ether that is forced in, as by `selfdestruct`, or that arrives before the deployment is complete.
  It can never leave, and does not change what the program does.
  See @{seclink("guide-verified-solidity-programming")}.
- **The size of payments.**
  The verifier assumes that a payment never makes the recorded balance exceed `UInt.max`.
  This is true of ether, of which there is far less.
  For a token it relies on the token, and `vr_assumptions` in `verify.json` lists each such payment.
- **The number of entries in a `Map`.**
  The verifier assumes that `size` and `count` are at most `UInt.max`.
  Every entry takes a write in a transaction, and `UInt.max` is at least 2^64 - 1, so no `Map` gets that large.
- **What an approval was for.**
  A proof that two owners agreed says nothing about whether they saw the same payment.
  Let a call that approves something say what it approves, and number the proposals, so that a late approval cannot be used for the next one.
- **Order and timing.**
  Front-running, delays and the choice of transactions by block producers.
  Two steps can be in the same block, and any number of blocks can be between them.
- **Hashes.**
  A commitment needs a random salt; `makeCommitment` adds one.
  Without it, a hash of a value with few possibilities gives the value away, and `unknowable` does not notice.
- **Other contracts and tokens.**
  Calls to them are trusted to behave as declared.
  A token must move exactly the amount asked: **tokens that take a fee on transfer, and tokens that rebase, are not supported**, and nothing detects them.
  The contract then holds less than the proofs say, and its last payouts can fail.
  On Ethereum, a token that returns nothing works, and one that returns `false` reverts the step.
  Whatever a token, a recipient of ether or another contract calls while a step runs, it cannot start another step.
  This is a check when the contract runs, and not a proof.
  See @{seclink("vsp-tokens")}.
- **Precompiles, system contracts and EVM code.**
  See [the next section](##guide-verum-guarantees-evm).
- **Sums over a `Map`.**
  `Map.sum` cannot be proved, but [another form of the sum can](##vsp-map-invariants).
  It does not show whose account changed, or who was paid, and it does not prove a transfer between two accounts.
- **Imported `.rsh` modules.**
  Verum's refusals, such as the ban on `assume`, do not apply inside them.
  `--verum-only` refuses a program that has any; see @{seclink("guide-verum-only")}.
- **The tools.**
  The compiler, its verifier, Z3, `solc` and the target chain are trusted.
  The verifier [has been wrong](##guide-verum-guarantees-fixed).
  Proofs are about the program, and the translation to Solidity and TEAL is tested but not proved correct.

## {#guide-verum-guarantees-evm} Reads with `Contract.evmRead`

With [`Contract.evmRead`](##guide-verum-evm) a program reads from a precompile or a system contract, or runs EVM code of its own.

- **Proved:** every claim of the program, whatever the read answers.
  The verifier does not even assume that two equal reads agree.
- **Checked when the contract is deployed:** the example.
  The constructor runs it, and reverts if it fails or gives another answer than the one you wrote.
  It is one case, on one chain, on one day.
  An example [that uses the block that deploys](##evm-read-deploy) is another case in each deployment, so the case that you tested is not the one that the constructor runs.
- **Checked when the contract runs:** that the answer has the right size.
  A read that fails reverts the step, so nobody can choose a branch by giving too little gas.
  The exception is an address whose code hides that a call of its own ran out of gas; precompiles make no calls.
- **Trusted:** that the address, or your code, does what you think.
  The verifier does not look at it.
  Another chain can have something else at the same address, or another meaning for the same opcode.
  If a chain removed a precompile later, a read with `gives: Maybe(T)` would answer `None`, and any other would revert.

`vr_assumptions` lists every such read, with its address or the SHA-256 digest of its code.

Anyone can call the code that a program brings, so the compiler refuses opcodes that could remove or change it.
**If it reports an opcode that it does not know, that protection rests on you**: it cannot say what the opcode lets a stranger do, or whether it read the bytes after it correctly.

Some answers are chosen by others.
Whoever sends a transaction chooses its blobs, and so what `BLOBHASH` gives, and whoever builds the block influences `PREVRANDAO`.

## {#guide-verum-guarantees-fixed} Proofs from before 2027/01/02

Until 2027/01/02, the verifier could prove claims that are false, or leave out one that it should have made.
If you have deployed a contract that an earlier compiler verified, compile its source again.
If it no longer verifies, read the failure as a possible bug in the deployed contract.

Until 2026/12/25, a calculation in a branch was taken to be in range on every path.
This program verified, although `amount` can be more than the account has:

```verum
let left = if old >= amount { old - amount } else { 0 }
assert(amount <= old, "nobody takes more than they have")
```

A bank with that mistake let one account withdraw the savings of another.
`+`, `*`, `muldiv` and casts to a narrower integer had the same fault, and so did ordinary `.rsh` programs.

Until 2026/12/26, `muldiv` had another.
On Ethereum, `a * b` in `muldiv(a, b, c)` wraps if it is too large, and the verifier computed it exactly.
So this was proved, although 2^255 shares cost nothing:

```verum
let cost = muldiv(shares, 2, 2)
assert(cost == shares, "a share costs what it is worth")
```

Now the compiler demands a bound on the product.
Also, `verifyMuldiv` in a consensus step was assumed to hold, and the contract did not check it.
Now it does.

Until 2026/12/26, an `enforce` or a `require` in an invariant was assumed to hold too.
Only the contract checks those, and it does not have the invariant.
With this function in the invariant, `n == 7` was proved, although callers chose `n`:

```verum
fn seven(n: UInt) -> Bool { enforce(n == 7, "n is 7"); true }
```

Now they are proved with the invariant.

Until 2026/12/27, each step was assumed to be exactly one block after the step before, and the first to be in block 0.
So after a time lock, anything was proved:

```verum
enforce(thisConsensusTime() >= start + 10, "too early")
assert(this == Host, "only the Host is paid")
```

Now the verifier assumes only that time does not go back.

Until 2026/12/28, `unknowable` lost track of a value that the program computes twice.
If one copy was published, a claim about the other was still accepted:

```verum
let _a = _s % 10
let _b = _s % 10
let digit = reveal(_a)     // published in the next step
unknowable(Bob, Alice(_b))
```

Now the two count as one value.

Until 2027/01/01, a truncating cast `UInt(w, true)` was taken to keep its value, and so to show that `w` fits in a `UInt`.
On Algorand it keeps the low 64 bits, so these were proved, and are false there for `w` of 2^64 or more:

```verum
let t = UInt(w, true)
assert(UInt256(t) == w, "the cast keeps the value")
assert(w <= UInt256(UInt.max), "w fits in a UInt")
```

What followed from them was proved as well, such as that `x * 2^64` does not overflow.
Now the verifier takes the result to be `w` modulo `UInt.max + 1`.
Ethereum was not affected: its `UInt` is as wide as `UInt256`, so the cast never changes a value there.

Until 2027/01/02, `muldiv(a, b, c)` was accepted for a `c` that can be zero, if `c` was the same value as `a` or `b`, or if one of those was the number 0.
The compiler knew the result without a division, and did not claim that there is one.
With this function, whoever held all shares could take the pot, and so could anybody if there were none:

```verum
fn worth(shares: UInt, pot: UInt, supply: UInt) -> UInt = muldiv(shares, pot, supply)
let out = worth(supply, pot, supply)
```

No claim that was proved was false, but one was missing: that nothing is divided by zero.
Now the compiler makes it.

Until 2027/01/02, the sum `start + n` in Reach's `BytesDyn.slice(d, start, n)` was taken not to overflow.
So where only a `start` near `UInt.max` was left, the slice was accepted, and anything was proved after it:

```reach
check(start > UInt.max - 10);
const z = BytesDyn.slice(d, start, 32);
assert(1 == 2);
```

Now the verifier proves that `start` is at most the length minus `n`.

Also, `Map.reduce` must not depend on the order of the entries.
The verifier relied on that without checking it, and now proves it.

A correct program may need one more line.
The verifier puts no upper bound on a published value, and the mistake sometimes supplied one by accident.
Add `check(x <= UInt.max)`, which always holds when the contract runs.

The verifier itself is not proved correct.
Test what matters, as well as proving it.

These are claims about a Verum program.
They say nothing about another contract that was compared with it; see @{seclink("guide-verum-hunt")}.

## {#guide-verum-guarantees-vacuous} The warning about proofs of nothing

The compiler gives warning @{seclink("RW0010")} when the conditions of a step contradict each other.
Such a step always fails, so every claim after them is proved, and means nothing.
It gives the same warning for `.rsh` programs.
**No warning does not mean that every step can succeed.**

It says nothing when:

- a step contradicts the condition of an `if`, a `match` or a loop, because a branch that cannot be reached is normal;
- the conditions are inside an `if` that has no publication in it, and only that branch is impossible;
- a result is out of range each time, in a program that turned off the proofs about arithmetic;
- the solver gives up on a path, which `vr_vacuousUndecided` counts, or the search takes more than 30 seconds, when `vr_vacuous` is `null`.

## {#guide-verum-guarantees-stuck} The warning about stuck money

The compiler gives warning @{seclink("RW0007")} when a program can hold money and no step pays it out, or none can without one named account.
It gives the same warning for `.rsh` programs.
**It is not a proof, in either direction.**

It checks each place where the program waits for a transaction, and each currency.
A way out is a step that ends the program, or that pays some of the currency and takes in none of it.
Then it leaves out one account at a time, and warns if no way out remains.

**It warns, and the money is not stuck**, when:

- a step takes in and pays out amounts that it cannot compare, as in a pool whose only function is a swap;
- everything was paid out, but no invariant says `balance() == 0` in those words;
- the money belongs to the account that it names, as in `examples/verum/08-escrow`;
- the account that it names cannot disappear.

**It says nothing, and money can get stuck**, when:

- the way out depends on a condition that is never true, but is not plainly `false`;
- only part of the money can leave;
- the account that it needs can change in a loop, as in "only the highest bidder can withdraw";
- the rule for who may act is one that it does not read, such as membership of a `Map`, or an account that the step itself looks up in an array;
- more than one account stops responding, or the others miss their deadlines:
  after the deadline of `examples/verum/12-agent-coordination`, only the proposer can end it;
- a deadline is so far away that it never comes;
- a recipient refuses to be paid;
- the money is not in `balance()`, such as ether that was forced in.

To avoid the problem, let anyone take the step that pays, and pay a fixed account.
In `examples/verum/09-auction` only the seller can close, so an absent seller locks the highest bid.
Here anyone can close once the deadline has passed, and the seller is still the one who is paid:

```verum
on api Bidder.close() as k {
  enforce(thisConsensusTime() >= deadline, "too early")
  k(())
  next (leader, held, false)
}
```

If several accounts are owed money, let each collect their own in a step of their own, so that one who is absent, or refuses to be paid, blocks only themselves.
`examples/verum/14-pull-auction` does both: anyone can close it, and the seller and the losing bidders collect what they are owed.
