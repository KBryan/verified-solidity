/-!
# Ways in which evaluation can stop

`reachc` treats these differently, and so does this model.

* An **obligation** is proved by the verifier before any Solidity is emitted.
  A program for which it can fail is refused, and the emitted code does not
  test it. "Failure" of an obligation is therefore not an event on the chain.
* A **refusal** is a test in the emitted contract. It reverts the call.

`Stop.stuck` is neither: it marks an expression that has no meaning, such as
`1 + true`. Well-typed expressions are proved never to reach it.
-/

namespace Verum

/-- The classified failures of an expression. -/
inductive Failure where
  /-- The result of `+` or `*` is larger than `UInt.max`. -/
  | overflow
  /-- The result of `-` is less than zero. -/
  | underflow
  /-- `/` or `%` by zero. -/
  | divByZero
  /-- `assert(e)` where `e` is false. -/
  | assertion
  /-- `check(e)` or `enforce(e)` where `e` is false. -/
  | check
  deriving Repr, DecidableEq

/-- What a failure is in the production compiler. -/
inductive FailureClass where
  /-- Proved before the contract exists. The reference interpreter calls a
  failure a *false claim*. -/
  | obligation
  /-- Tested when the contract runs. The reference interpreter calls a failure
  *refused*. -/
  | refusal
  deriving Repr, DecidableEq

def Failure.classify : Failure → FailureClass
  | .check => .refusal
  | _ => .obligation

/-- Why the evaluator gave no value. -/
inductive Stop where
  | fail (f : Failure)
  | stuck
  deriving Repr, DecidableEq

/-- The results of the inductive semantics, among those of the evaluator. -/
def embed {α : Type} : Except Failure α → Except Stop α
  | .ok v => .ok v
  | .error f => .error (.fail f)

@[simp] theorem embed_ok {α : Type} (v : α) : embed (.ok v) = .ok v := rfl
@[simp] theorem embed_error {α : Type} (f : Failure) :
    embed (.error f : Except Failure α) = .error (.fail f) := rfl

theorem embed_injective {α : Type} {r s : Except Failure α} (h : embed r = embed s) : r = s := by
  cases r <;> cases s <;> simp_all [embed]

end Verum
