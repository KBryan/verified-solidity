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
| A secret stays secret until it is published | **only if you write** `unknowable` | proved, assuming the hash is ideal |
| A participant cannot lock the others out | **only if you write** `within` | not checked; the compiler does not ask for a deadline |
| Money can eventually be withdrawn | **not checked** | test it |
| The contract holds only what the program knows of | **no** | see [below](##guide-verum-guarantees-outside) |
| The contract does what you meant | **not checked** | review and test it |

A claim that the solver cannot decide counts as a failure, so it is never accepted.

## {#guide-verum-guarantees-outside} Outside the verifier

- **Whether steps can happen.**
  The verifier proves that every step that happens is safe.
  A contract that never pays anyone verifies if it never ends.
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
- **What an approval was for.**
  A proof that two owners agreed says nothing about whether they saw the same payment.
  Let a call that approves something say what it approves, and number the proposals, so that a late approval cannot be used for the next one.
- **Order and timing.**
  Front-running, delays and the choice of transactions by block producers.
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
- **Sums over a `Map`.**
  The verifier has limited knowledge of a `Map` as a whole.
  See @{seclink("guide-loop-invs")}.
- **Imported `.rsh` modules.**
  Verum's refusals, such as the ban on `assume`, do not apply inside them.
- **The tools.**
  The compiler, Z3, `solc` and the target chain are trusted.
  Proofs are about the program, and the translation to Solidity and TEAL is tested but not proved correct.
