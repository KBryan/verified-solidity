import Verum

/-!
# Tests of the evaluator, the type checker and the compiler

`#guard` runs while this file is compiled, so a build is a test run. These are
examples and not proofs: the theorems are in `Verum`.
-/

namespace Verum.Tests

/-- The number, or the failure. -/
def run (e : Expr) : Except (Option Failure) Nat :=
  match eval [] e with
  | .ok (.uint w) => .ok w.toNat
  | .ok (.bool b) => .ok b.toNat
  | .ok _ => .error none
  | .error (.fail f) => .error (some f)
  | .error .stuck => .error none

def gives (e : Expr) (n : Nat) : Bool := match run e with
  | .ok m => m == n
  | _ => false

def fails (e : Expr) (f : Failure) : Bool := match run e with
  | .error g => g == some f
  | _ => false

def stuck (e : Expr) : Bool := match run e with
  | .error none => true
  | _ => false

def n (k : Nat) : Expr := .uint (.ofNat 256 k)
def top : Expr := n uintMax
def boom : Expr := .arith .div (n 1) (n 0)

/-! ## Arithmetic: at the ends of the range, nothing wraps and nothing saturates -/

#guard gives (.arith .add top (n 0)) uintMax
#guard fails (.arith .add top (n 1)) .overflow
#guard gives (.arith .sub (n 5) (n 5)) 0
#guard fails (.arith .sub (n 0) (n 1)) .underflow
#guard gives (.arith .mul (n (2 ^ 128)) (n (2 ^ 127))) (2 ^ 255)
#guard fails (.arith .mul (n (2 ^ 128)) (n (2 ^ 128))) .overflow
#guard gives (.arith .mul (n 0) top) 0
#guard gives (.arith .div (n 7) (n 2)) 3
#guard gives (.arith .mod (n 7) (n 2)) 1
#guard fails (.arith .div (n 0) (n 0)) .divByZero
#guard fails (.arith .mod (n 7) (n 0)) .divByZero
#guard gives (.cmp .lt (n 0) top) 1
#guard gives (.cmp .gt (n 0) top) 0

/-! ## What is evaluated, and in which order -/

#guard gives (.ite (.bool true) (n 1) boom) 1
#guard gives (.ite (.bool false) boom (n 2)) 2
#guard fails (.ite (.bool true) boom (n 2)) .divByZero
#guard gives (.and (.bool false) (.eq boom (n 1))) 0
#guard gives (.or (.bool true) (.eq boom (n 1))) 1
#guard fails (.and (.bool true) (.eq boom (n 1))) .divByZero
#guard fails (.arith .add (.arith .sub (n 0) (n 1)) boom) .underflow
#guard fails (.arith .add boom (.arith .sub (n 0) (n 1))) .divByZero
-- A binding that is not used is evaluated.
#guard fails (.letE "x" boom (n 1)) .divByZero
#guard gives (.letE "x" (n 2) (.arith .mul (.var "x") (.var "x"))) 4

/-! ## Claims are not checks -/

#guard fails (.assertE (.bool false) (n 1)) .assertion
#guard fails (.checkE (.bool false) (n 1)) .check
#guard Failure.assertion.classify == .obligation
#guard Failure.check.classify == .refusal
#guard gives (.assertE (.bool true) (.checkE (.bool true) (n 1))) 1

/-! ## Expressions without a type are stuck, and the checker refuses them -/

#guard stuck (.var "x")
#guard stuck (.arith .add (n 1) (.bool true))
#guard (Expr.infer [] (.var "x")).isNone
#guard (Expr.infer [] (.arith .add (n 1) (.bool true))).isNone
#guard (Expr.infer [] (.eq (n 1) (.bool true))).isNone
-- Verum has no shadowing.
#guard (Expr.infer [] (.letE "x" (n 1) (.letE "x" (n 2) (.var "x")))).isNone

/-! ## Data types and `match` -/

open Inventory

def used (item : Value) : Option Env :=
  match eval [("item", item)] use.body with
  | .ok (.record r) => some r
  | _ => none

def points (item : Value) : Option Nat := do
  match (← used item).lookup "points" with
  | some (.uint w) => some w.toNat
  | _ => none

def left (item : Value) : Option Name := do
  match (← used item).lookup "left" with
  | some (.data c _) => some c
  | _ => none

def held (c x : Name) (k : Nat) : Value := .data c (.record [(x, .uint (.ofNat 256 k))])

#guard points (.data "Empty" .unit) == some 0
#guard points (held "Potion" "doses" 0) == some 0
#guard points (held "Potion" "doses" 1) == some 10
#guard left (held "Potion" "doses" 1) == some "Empty"
#guard left (held "Potion" "doses" 2) == some "Potion"
#guard points (held "Sword" "damage" 7) == some 7
#guard left (held "Sword" "damage" 7) == some "Sword"
#guard (Expr.infer [("item", .data item)] missingCase).isNone

/-- The first arm that matches is taken, and a guard that is false falls
through to the next one. -/
def guarded (g : Bool) : Expr :=
  .matchE (n 5) (.ofList [(.bind "x", .bool g, .var "x"), (.wild, .bool true, n 0), (.wild, .bool true, boom)])

#guard gives (guarded true) 5
#guard gives (guarded false) 0
-- Guards do not make a match exhaustive.
#guard (Expr.infer [] (.matchE (n 5) (.ofList [(.wild, .bool true, n 0)]))).isSome
#guard (Expr.infer [] (.matchE (n 5) (.ofList [(.wild, .cmp .lt (n 0) (n 1), n 0)]))).isNone

/-! ## The compiler: both forms, on many inputs -/

def edges : List Word :=
  [0, 1, 2, 3, .ofNat 256 (2 ^ 128 - 1), .ofNat 256 (2 ^ 128), .ofNat 256 (2 ^ 255),
    .ofNat 256 (uintMax - 1), .ofNat 256 uintMax]

/-- The guarded code does what the source does, and the erased code too, if no
obligation fails. -/
def agree (f : Fn) : Bool :=
  match compile .guarded [some "b", some "a"] f.body, compile .erased [some "b", some "a"] f.body with
  | some c, some c' => edges.all fun a => edges.all fun b =>
    match eval (Calculator.args a b) f.body, Target.run c [b, a], Target.run c' [b, a] with
    | .ok (.uint v), .ok [w, _, _], .ok [w', _, _] => v == w && v == w'
    | .error (.fail g), .error (.revert k), r =>
      k == g.code && (g.classify == .obligation || match r with
        | .error (.revert k) => k == g.code
        | _ => false)
    | _, _, _ => false
  | _, _ => false

#guard agree Calculator.min
#guard agree Calculator.max
#guard agree Calculator.average
#guard agree Calculator.badAverage
#guard agree Calculator.divide
-- Records, data types and `match` are not compiled, and never silently.
#guard (compile .guarded [some "item"] Inventory.use.body).isNone

end Verum.Tests
