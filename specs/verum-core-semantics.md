# Verum Core: a formal semantics

Version `verum-core/1`, for Verum 0.1 as of compiler 0.1.14.
The definitions are in Lean 4, in [`research/verum/formal/lean`](../research/verum/formal/lean/README.md); this document says them in ordinary notation, and says what each has to do with the compiler.

The production compiler is not verified by this.
What is proved is about the definitions below.
That they describe Verum is supported by reading the compiler and by [tests](#evidence-that-this-is-verum), and not by a proof.

## What is modelled

| Core | Verum | `Reach.Verum.Syntax` |
|---|---|---|
| `uint n` | `7` | `ENum` |
| `bool b` | `true` | `EBool` |
| `unit` | `()` | `EUnit` |
| `var x` | `x` | `EName` |
| `arith`: `+ - * / %` | the same | `EBin` |
| `cmp`: `< <= > >=` | the same | `EBin` |
| `eq` | `a == b`, on `UInt` and `Bool` | `EBin "=="` |
| `not (eq a b)` | `a != b` | `EBin "!="` |
| `not`, `and`, `or` | the same | `ENot`, `EBin` |
| `ite c t e` | `if c { t } else { e }` | `EIf` |
| `letE x e b` | `let x = e`, then `b` | `ILet` with `PName` |
| `assertE c b` | `assert(c)`, then `b` | `IExpr` of an `ECall` of `assert` |
| `checkE c b` | `check(c)` or `enforce(c)`, then `b` | `IExpr` of an `ECall` of `check` or `enforce` |
| `call args b` | `f(a, b)`, a pure function | `ECall`, `IFn` |
| `record`, `proj` | `{ x: 1 }`, `r.x` | `ERec`, `EDot` |
| `ctor` | `Potion { doses: 1 }`, `Empty` | `ECtorRec`, `EName` |
| `matchE` | `match e { p if g => b }` | `EMatch`, `Arm`, `MPat` |

`Import.lean` reads functions in this syntax from the [production parser](../research/verum/formal/production-correspondence.md), except records, data types and `match`.
The models of whole programs are written by hand.
An API step, a payment, a transfer and a loop are not expressions: see [Protocols](#protocols).

`call` has the body of the function in place.
Verum has no recursion, and Reach also evaluates a call by putting the body in place, so nothing is lost.
The body sees its parameters and nothing else.

## Types

`τ ::= UInt | Bool | () | { x₁: τ₁, … } | C₁ τ₁ | C₂ τ₂ | …`

`Γ ⊢ e : τ` says that `e` has the type `τ` where the names have the types in `Γ`.
Some of the rules (`HasTy`):

```text
Γ(x) = τ            Γ ⊢ a : UInt   Γ ⊢ b : UInt       Γ ⊢ e : τ   x ∉ Γ   Γ, x:τ ⊢ b : σ
─────────           ───────────────────────────       ──────────────────────────────────
Γ ⊢ x : τ           Γ ⊢ a + b : UInt                  Γ ⊢ let x = e; b : σ

Γ ⊢ c : Bool   Γ ⊢ t : τ   Γ ⊢ e : τ                  Γ ⊢ e : τ   the arms cover τ   each arm : σ
────────────────────────────────────                  ─────────────────────────────────────────────
Γ ⊢ if c { t } else { e } : τ                         Γ ⊢ match e { … } : σ
```

`x ∉ Γ` is Verum's rule that a name is never bound again.

## Evaluation

`⟨e, ρ⟩ ⇓ v` says that `e` has the value `v` where the names have the values in `ρ`.
`⟨e, ρ⟩ ⇓ f` says that it fails, with the category `f`.
`Eval` is this relation, given by rules.
`eval` is a function that computes it, written separately; that the two agree is a theorem, `eval_iff`.
They share one definition, `Pat.matches`, which says whether a value matches a pattern and what it binds.
So `eval_iff` is no evidence that patterns are right; fixtures and tests are.

```text
⟨a, ρ⟩ ⇓ x   ⟨b, ρ⟩ ⇓ y   x + y ≤ UInt.max           ⟨a, ρ⟩ ⇓ x   ⟨b, ρ⟩ ⇓ y   x + y > UInt.max
──────────────────────────────────────────           ──────────────────────────────────────────
⟨a + b, ρ⟩ ⇓ x + y                                   ⟨a + b, ρ⟩ ⇓ overflow

⟨a, ρ⟩ ⇓ f                    ⟨c, ρ⟩ ⇓ true   ⟨t, ρ⟩ ⇓ r                ⟨a, ρ⟩ ⇓ false
──────────────────            ───────────────────────────────           ──────────────────────
⟨a + b, ρ⟩ ⇓ f                ⟨if c { t } else { e }, ρ⟩ ⇓ r            ⟨a and b, ρ⟩ ⇓ false
```

Operands are evaluated from left to right, and the first failure is the result.
`and` and `or` leave out the second operand if the first decides.
A binding is evaluated also if its name is not used.
The first arm of a `match` whose pattern matches and whose guard is true is taken.

An expression without a type, such as `1 + true`, has neither a value nor a failure: `eval` says `stuck`, and no rule applies.
`progress` proves that this does not happen to an expression with a type.

## Numbers

A `UInt` is a bit vector of 256 bits.
It was chosen over `Fin (2^256)` because the operations of the target machine are those of bit vectors, which wrap, and because it computes quickly.
What an operation *should* give is said on natural numbers (`ArithRel`), and `arith_iff` proves that the checked operations on words give just that.
Nothing wraps, nothing saturates, and `Nat` subtraction, which stops at zero, is never the meaning of `-`.

The verifier knows less than this model: to it, `UInt.max` is some number that is at least 2^64 − 1, so that its proofs hold for Algorand as well.
A program can therefore be refused although no failure is possible on Ethereum.

## Four things that look alike

| | In Verum | When it is false | In the model |
|---|---|---|---|
| Static assertion | `assert` outside a protocol | the compiler evaluates it, and refuses the program | a theorem, or a `#guard`, about a function |
| Verification obligation | `assert` in a protocol, no overflow, no underflow, no division by zero, covered transfers, an empty contract at the end | `reachc --sol` refuses the program, and **no contract exists**. The emitted code does not test it | `overflow`, `underflow`, `divByZero`, `assertion`; `Fault` in a protocol |
| Run-time check | `check`, `enforce`, who may call, time, payment | the call is reverted | `check`; `Reason` in a protocol |
| Assumption | none can be written: Verum refuses `assume` | | the hypotheses of a theorem |

So `overflow` in the model is not something that happens on the chain.
It marks the runs that the verifier has to exclude.
`Holds ρ e` says that no obligation of `e` fails under `ρ`, and `Verified Γ e` that none fails under any `ρ` of the types `Γ`.
That is what the verifier has to establish.
For `average` in level 02, Lean proves it too.

The verifier also has obligations in both branches of an `if`, each under its condition.
Evaluation takes one branch, and `Verified` quantifies over the environments, which gives the same: a branch that some input reaches must be safe for that input.

## Compilation

`compile` translates expressions with numbers, booleans, bindings, conditionals, assertions, checks and calls to a [stack machine](../research/verum/formal/lean/Verum/Compiler/Target.lean) with untyped words, wrapping arithmetic, jumps and reverts.
It has two modes, which are two ways to treat obligations:

* `guarded` tests each one, with the formulas of `safeAdd`, `safeSub`, `safeMul`, `safeDiv` and `safeMod` in `hs/sol/stdlib_reach.sol`;
* `erased` tests none, as `reachc --sol` does with `unsafeAdd` and the others, which are `unchecked`.

`compile_correct` proves that guarded code does what the source says, for values and for failures.
`verified_erasure` proves that erased code does the same as guarded code if the expression is `Verified`.
`erasure_needs_verification` shows that it does not otherwise: `0 - 1` gives `UInt.max`.

**This is a restricted research compiler.**
It is not the compiler that anyone uses, and proves nothing about the one they do.
It shows that the scheme of `reachc --sol`, verify and then leave out the tests, is sound for this language and machine.

## Protocols

`Step P σ a σ'` is written `Contract.Step C env w a m w' r`.
In the world `w`, which is a state and a ledger, the action `a` with the message `m` is accepted; it leads to `w'`, and the receipt `r` has its answer, its transfers, and whether the program ended.
A call is tested in this order: state, time, caller, `check`, payment.
Then the body runs, and the transfers are made in order.

* `env` says for each account and amount whether the account takes the payment. If one does not, the whole call is refused, and nothing has changed.
* The caller must have what it pays.
* A call that is not accepted leaves the world as it was. The fee for it is not modelled.
* A `Fault` is an obligation that fails: a failed claim, a transfer that is not covered, or money left at the end. `no_fault` proves for both case studies that there is none in a world that can be reached.

Not modelled: tokens, other contracts that are called or call back, events, views, commitments, gas, and ether that is forced into a contract.

## Evidence that this is Verum

The same [fixtures](../research/verum/formal/lean/README.md#fixtures) are run on the model and on the [reference interpreter](../research/verum/assurance/reference-interpreter.md), which share no code.
The same programs are run on the interpreter and as emitted Solidity on a local EVM, by `scripts/check-verum-differential.sh`.
On 2026-12-25 the model agreed with the interpreter on 1458 cases of 18 functions and on 175 sequences of calls to four programs.
The interpreter agreed with the emitted Solidity on 100 sequences for each of the four, which include those 175 (`SEED=1`, `CALLS=16`).
`reachc --sol` failed to prove a claim in just the 8 functions where the cases have a failed obligation, and of the same categories.
Since 2026-12-27 the model takes these functions from the production parser, and 40 random functions were added, with 3240 cases.
20 of them are also run as a contract; see [production-correspondence.md](../research/verum/formal/production-correspondence.md).
These are examples that agree, and not a proof.

## Where the implementations differ

Found on 2026-12-25, with compiler 0.1.14.
None is known to make an accepted program do something wrong.

| Case | `reachc --sol` | Reference interpreter | Model |
|---|---|---|---|
| `Red == Blue`, on a data type | accepts it | cannot run it | has no type |
| `() == ()` | accepts it | runs it | has no type |
| A literal of 2^256 | refuses it, `RC0000` | takes it as a number | cannot be written |
| `let a = …` where `a` is bound | refuses it, `RP0014` | takes the inner one | has no type; evaluation takes the inner one |

The language reference asks only that both sides of `==` have the same type, so data types are allowed.
The interpreter and the model are both narrower than the language here.
So neither found that compiler 0.1.14 also compared payloads that are not in use, and could give `false` for equal values ([#141](https://github.com/KBryan/verified-solidity/issues/141)), which has been corrected since.

On 2026-12-27 the random functions found that `reachc` made no claim for an operation on two literals, so that `(3 - 7) + 9` was accepted.
The interpreter and the model both say `underflow`, as the reference does, and `reachc` has been [corrected](../research/verum/formal/production-correspondence.md#what-it-found).

## Not in the core

Addresses, bytes, strings, tuples, arrays, maps, `Option` from the standard library, integers with a sign, fixed-point numbers, refinement types, interfaces of participants, `reveal`, commitments, tokens, `parallel` and `loop`.
In a `match`, exhaustiveness is judged more strictly than by the compiler: an arm without a guard must take everything, or there must be one for each constructor, or one for each of `true` and `false`.
Nested patterns are evaluated as in Verum, but do not count towards exhaustiveness unless they take every value.
[open-obligations.md](../research/verum/formal/open-obligations.md) says what each would need.
