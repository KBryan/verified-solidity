import Verum.Core.Syntax
import Verum.Compiler.Target

/-!
# A restricted research compiler

**This is not the compiler `reachc`.** It translates the part of Verum Core
that has no records and no data types to a small stack machine, so that
something can be proved about a real change of representation:

* names become depths in the stack;
* `Bool` and `()` become words;
* `if`, `and` and `or` become jumps;
* a call becomes its body, on a stack where its arguments are;
* a checked operation becomes a wrapping one, with or without a guard.

`Mode` is about the last point. `reachc --sol` proves each obligation, and
then writes the operation in an `unchecked` block. `erased` is like that.
`guarded` tests each obligation when the code runs, with the formulas of
`safeAdd`, `safeSub`, `safeMul`, `safeDiv` and `safeMod` in
`hs/sol/stdlib_reach.sol`.
-/

namespace Verum

open Target

inductive Mode where
  /-- Test every obligation when the code runs. -/
  | guarded
  /-- Trust that every obligation was proved, and test none. -/
  | erased
  deriving Repr, DecidableEq

/-- The word that a `revert` gives for each failure. -/
def Failure.code : Failure → Word
  | .overflow => 1
  | .underflow => 2
  | .divByZero => 3
  | .assertion => 4
  | .check => 5

/-- What is on the stack: a named value, or an unnamed one. -/
abbrev Layout := List (Option Name)

/-- The depth of the latest value with a name. -/
def Layout.slot : Layout → Name → Option Nat
  | [], _ => none
  | some y :: r, x => if x = y then some 0 else (Layout.slot r x).map (· + 1)
  | none :: r, x => (Layout.slot r x).map (· + 1)

/-- Take the top, and revert if it is zero. -/
def require (f : Failure) : Code := [.isZero, .jumpIfZero 1, .revert f.code]

/-- Take the top, and revert unless it is zero. -/
def refuse (f : Failure) : Code := [.jumpIfZero 1, .revert f.code]

/-- What becomes of an `assert`, with its condition on top of the stack. The
condition is computed even if it is not tested, since it may hold a `check`. -/
def claim : Mode → Code
  | .guarded => require .assertion
  | .erased => [.pop]

/-- The code of an operator, with `y` on top of the stack and `x` below. -/
def ArithOp.code : Mode → ArithOp → Code
  | .erased, .add => [.add]
  | .erased, .sub => [.swap, .sub]
  | .erased, .mul => [.mul]
  | .erased, .div => [.swap, .div]
  | .erased, .mod => [.swap, .mod]
  -- `require((z = x + y) >= x)`
  | .guarded, .add => [.dup 1, .add, .dup 1, .dup 1, .lt] ++ refuse .overflow ++ [.slide 1]
  -- `require((z = x - y) <= x)`
  | .guarded, .sub => [.dup 1, .sub, .dup 0, .dup 2, .lt] ++ refuse .underflow ++ [.slide 1]
  -- `require(y == 0 || (z = x * y) / y == x)`
  | .guarded, .mul =>
    [.dup 1, .dup 1, .mul, .dup 1, .jumpIfZero 8, .dup 1, .dup 1, .div, .dup 3, .eq] ++
      require .overflow ++ [.slide 2]
  -- `require(y != 0); z = x / y`
  | .guarded, .div => [.dup 0] ++ require .divByZero ++ [.swap, .div]
  | .guarded, .mod => [.dup 0] ++ require .divByZero ++ [.swap, .mod]

/-- With `y` on top of the stack and `x` below. -/
def CmpOp.code : CmpOp → Code
  | .lt => [.swap, .lt]
  | .le => [.lt, .isZero]
  | .gt => [.lt]
  | .ge => [.swap, .lt, .isZero]

def Fields.keys : Fields → List Name
  | .nil => []
  | .cons x _ fs => x :: fs.keys

mutual

/-- The code of an expression, which leaves its value on top of the stack.
`none` for what this compiler does not support. -/
def compile (m : Mode) (Δ : Layout) : Expr → Option Code
  | .uint n => some [.push n]
  | .bool b => some [.push (ofBool b)]
  | .unit => some [.push 0]
  | .var x => do
    let i ← Δ.slot x
    some [.dup i]
  | .arith op a b => do
    let ca ← compile m Δ a
    let cb ← compile m (none :: Δ) b
    some (ca ++ (cb ++ op.code m))
  | .cmp op a b => do
    let ca ← compile m Δ a
    let cb ← compile m (none :: Δ) b
    some (ca ++ (cb ++ op.code))
  | .eq a b => do
    let ca ← compile m Δ a
    let cb ← compile m (none :: Δ) b
    some (ca ++ (cb ++ [.eq]))
  | .not a => do
    let ca ← compile m Δ a
    some (ca ++ [.isZero])
  | .and a b => do
    let ca ← compile m Δ a
    let cb ← compile m Δ b
    some (ca ++ (.jumpIfZero (cb.length + 1) :: (cb ++ [.jump 1, .push 0])))
  | .or a b => do
    let ca ← compile m Δ a
    let cb ← compile m Δ b
    some (ca ++ (.jumpIfZero 2 :: .push 1 :: .jump cb.length :: cb))
  | .ite c t e => do
    let cc ← compile m Δ c
    let ct ← compile m Δ t
    let ce ← compile m Δ e
    some (cc ++ (.jumpIfZero (ct.length + 1) :: (ct ++ (.jump ce.length :: ce))))
  | .letE x e b => do
    let ce ← compile m Δ e
    let cb ← compile m (some x :: Δ) b
    some (ce ++ (cb ++ [.slide 1]))
  | .assertE c b => do
    let cc ← compile m Δ c
    let cb ← compile m Δ b
    some (cc ++ (claim m ++ cb))
  | .checkE c b => do
    let cc ← compile m Δ c
    let cb ← compile m Δ b
    some (cc ++ (require .check ++ cb))
  | .call args b => do
    let ca ← compileArgs m Δ args
    let cb ← compile m (args.keys.reverse.map some) b
    if args.keys.Nodup then some (ca ++ (cb ++ [.slide args.keys.length])) else none
  | .record _ | .proj _ _ | .ctor _ _ _ | .matchE _ _ => none

/-- Push the arguments, the last one on top. -/
def compileArgs (m : Mode) (Δ : Layout) : Fields → Option Code
  | .nil => some []
  | .cons _ e fs => do
    let ce ← compile m Δ e
    let cs ← compileArgs m (none :: Δ) fs
    some (ce ++ cs)

end

/-! ## What it supports -/

mutual

/-- No records, data types or `match`. -/
def Expr.supported : Expr → Bool
  | .uint _ | .bool _ | .unit | .var _ => true
  | .arith _ a b | .cmp _ a b | .eq a b | .and a b | .or a b | .letE _ a b
  | .assertE a b | .checkE a b => a.supported && b.supported
  | .not a => a.supported
  | .ite c t e => c.supported && (t.supported && e.supported)
  | .call args b => args.supported && b.supported
  | .record _ | .proj _ _ | .ctor _ _ _ | .matchE _ _ => false

def Fields.supported : Fields → Bool
  | .nil => true
  | .cons _ e fs => e.supported && fs.supported

end

end Verum
