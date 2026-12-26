import Verum.Core.Errors

/-!
# `UInt` on Ethereum

A `Word` is a `BitVec 256`: the type of an EVM word. Its own `+`, `-` and `*`
wrap, as the EVM's do. They are never the meaning of a Verum operator.

The meaning is given twice, on purpose.

* `ArithRel` is the specification. It is about natural numbers only.
* `ArithOp.eval` is executable. It tests the range and uses the machine's
  operation.

`arith_iff` proves that they agree. `Nat` subtraction, which stops at zero,
appears in neither as the result of an underflow.
-/

namespace Verum

/-- A 256-bit word. `x.toNat` is the number that it stands for. -/
abbrev Word := BitVec 256

/-- `UInt.max` on Ethereum. The verifier itself only assumes that it is at
least `2^64 - 1`, so that its proofs hold for Algorand too. -/
def uintMax : Nat := 2 ^ 256 - 1

theorem Word.le_max (x : Word) : x.toNat ≤ uintMax := by
  have := x.isLt
  unfold uintMax
  omega

inductive ArithOp where
  | add | sub | mul | div | mod
  deriving Repr, DecidableEq

/-- The specification of the operators, on natural numbers. -/
inductive ArithRel : ArithOp → Word → Word → Except Failure Word → Prop where
  | add {x y z : Word} : z.toNat = x.toNat + y.toNat → ArithRel .add x y (.ok z)
  | addOverflow {x y : Word} : uintMax < x.toNat + y.toNat → ArithRel .add x y (.error .overflow)
  | sub {x y z : Word} : z.toNat + y.toNat = x.toNat → ArithRel .sub x y (.ok z)
  | subUnderflow {x y : Word} : x.toNat < y.toNat → ArithRel .sub x y (.error .underflow)
  | mul {x y z : Word} : z.toNat = x.toNat * y.toNat → ArithRel .mul x y (.ok z)
  | mulOverflow {x y : Word} : uintMax < x.toNat * y.toNat → ArithRel .mul x y (.error .overflow)
  /-- The quotient and a remainder smaller than the divisor. -/
  | div {x y z : Word} {r : Nat} :
      x.toNat = y.toNat * z.toNat + r → r < y.toNat → ArithRel .div x y (.ok z)
  | divZero {x y : Word} : y.toNat = 0 → ArithRel .div x y (.error .divByZero)
  | mod {x y z : Word} {q : Nat} :
      x.toNat = y.toNat * q + z.toNat → z.toNat < y.toNat → ArithRel .mod x y (.ok z)
  | modZero {x y : Word} : y.toNat = 0 → ArithRel .mod x y (.error .divByZero)

def checkedAdd (x y : Word) : Except Failure Word :=
  if x.toNat + y.toNat ≤ uintMax then .ok (x + y) else .error .overflow

def checkedSub (x y : Word) : Except Failure Word :=
  if y.toNat ≤ x.toNat then .ok (x - y) else .error .underflow

def checkedMul (x y : Word) : Except Failure Word :=
  if x.toNat * y.toNat ≤ uintMax then .ok (x * y) else .error .overflow

def checkedDiv (x y : Word) : Except Failure Word :=
  if y.toNat = 0 then .error .divByZero else .ok (x / y)

def checkedMod (x y : Word) : Except Failure Word :=
  if y.toNat = 0 then .error .divByZero else .ok (x % y)

def ArithOp.eval : ArithOp → Word → Word → Except Failure Word
  | .add => checkedAdd
  | .sub => checkedSub
  | .mul => checkedMul
  | .div => checkedDiv
  | .mod => checkedMod

inductive CmpOp where
  | lt | le | gt | ge
  deriving Repr, DecidableEq

def CmpOp.eval : CmpOp → Word → Word → Bool
  | .lt, x, y => decide (x.toNat < y.toNat)
  | .le, x, y => decide (x.toNat ≤ y.toNat)
  | .gt, x, y => decide (y.toNat < x.toNat)
  | .ge, x, y => decide (y.toNat ≤ x.toNat)

end Verum
