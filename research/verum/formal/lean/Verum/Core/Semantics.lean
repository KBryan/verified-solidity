import Verum.Core.Types

/-!
# What an expression means

* `eval` runs an expression.
* `Eval ρ e r` is the judgement `⟨e, ρ⟩ ⇓ r`, where `r` is a value or a
  classified failure. Its rules do not mention `eval`, and take arithmetic
  from the specification `ArithRel`, and not from the operations that run. An
  expression without meaning has no derivation.

`Verum.Proofs.Correspondence` proves that they agree.

Operands, arguments and fields are evaluated from left to right, and the first
failure ends the evaluation. Only the chosen branch is evaluated.
-/

namespace Verum

/-- `none`: this model does not compare such values. -/
def Value.equal : Value → Value → Option Bool
  | .uint a, .uint b => some (decide (a = b))
  | .bool a, .bool b => some (decide (a = b))
  | _, _ => none

mutual

def eval (ρ : Env) : Expr → Except Stop Value
  | .uint n => .ok (.uint n)
  | .bool b => .ok (.bool b)
  | .unit => .ok .unit
  | .var x =>
    match ρ.lookup x with
    | some v => .ok v
    | none => .error .stuck
  | .arith op a b =>
    match eval ρ a with
    | .error s => .error s
    | .ok (.uint x) =>
      match eval ρ b with
      | .error s => .error s
      | .ok (.uint y) =>
        match op.eval x y with
        | .ok z => .ok (.uint z)
        | .error f => .error (.fail f)
      | .ok _ => .error .stuck
    | .ok _ => .error .stuck
  | .cmp op a b =>
    match eval ρ a with
    | .error s => .error s
    | .ok (.uint x) =>
      match eval ρ b with
      | .error s => .error s
      | .ok (.uint y) => .ok (.bool (op.eval x y))
      | .ok _ => .error .stuck
    | .ok _ => .error .stuck
  | .eq a b =>
    match eval ρ a with
    | .error s => .error s
    | .ok v =>
      match eval ρ b with
      | .error s => .error s
      | .ok w =>
        match v.equal w with
        | some r => .ok (.bool r)
        | none => .error .stuck
  | .not a =>
    match eval ρ a with
    | .error s => .error s
    | .ok (.bool x) => .ok (.bool (!x))
    | .ok _ => .error .stuck
  | .and a b =>
    match eval ρ a with
    | .error s => .error s
    | .ok (.bool false) => .ok (.bool false)
    | .ok (.bool true) =>
      match eval ρ b with
      | .error s => .error s
      | .ok (.bool y) => .ok (.bool y)
      | .ok _ => .error .stuck
    | .ok _ => .error .stuck
  | .or a b =>
    match eval ρ a with
    | .error s => .error s
    | .ok (.bool true) => .ok (.bool true)
    | .ok (.bool false) =>
      match eval ρ b with
      | .error s => .error s
      | .ok (.bool y) => .ok (.bool y)
      | .ok _ => .error .stuck
    | .ok _ => .error .stuck
  | .ite c t e =>
    match eval ρ c with
    | .error s => .error s
    | .ok (.bool true) => eval ρ t
    | .ok (.bool false) => eval ρ e
    | .ok _ => .error .stuck
  | .letE x e b =>
    match eval ρ e with
    | .error s => .error s
    | .ok v => eval ((x, v) :: ρ) b
  | .assertE c b =>
    match eval ρ c with
    | .error s => .error s
    | .ok (.bool true) => eval ρ b
    | .ok (.bool false) => .error (.fail .assertion)
    | .ok _ => .error .stuck
  | .checkE c b =>
    match eval ρ c with
    | .error s => .error s
    | .ok (.bool true) => eval ρ b
    | .ok (.bool false) => .error (.fail .check)
    | .ok _ => .error .stuck
  | .call args b =>
    match evalFields ρ args with
    | .error s => .error s
    | .ok vs => eval vs b
  | .record fs =>
    match evalFields ρ fs with
    | .error s => .error s
    | .ok vs => .ok (.record vs)
  | .proj e f =>
    match eval ρ e with
    | .error s => .error s
    | .ok (.record vs) =>
      match vs.lookup f with
      | some v => .ok v
      | none => .error .stuck
    | .ok _ => .error .stuck
  | .ctor _ c e =>
    match eval ρ e with
    | .error s => .error s
    | .ok v => .ok (.data c v)
  | .matchE e arms =>
    match eval ρ e with
    | .error s => .error s
    | .ok v => evalArms ρ v arms

def evalFields (ρ : Env) : Fields → Except Stop Env
  | .nil => .ok []
  | .cons x e fs =>
    match eval ρ e with
    | .error s => .error s
    | .ok v =>
      match evalFields ρ fs with
      | .error s => .error s
      | .ok vs => .ok ((x, v) :: vs)

def evalArms (ρ : Env) (v : Value) : Arms → Except Stop Value
  | .nil => .error .stuck
  | .cons p g b rest =>
    match p.matches v with
    | none => evalArms ρ v rest
    | some δ =>
      match eval (δ ++ ρ) g with
      | .error s => .error s
      | .ok (.bool true) => eval (δ ++ ρ) b
      | .ok (.bool false) => evalArms ρ v rest
      | .ok _ => .error .stuck

end

/-- What a comparison says, on natural numbers. -/
def CmpOp.holds : CmpOp → Nat → Nat → Prop
  | .lt, x, y => x < y
  | .le, x, y => x ≤ y
  | .gt, x, y => y < x
  | .ge, x, y => y ≤ x

/-- Two values of the same base type, and whether they are the same. -/
inductive EqRel : Value → Value → Bool → Prop where
  | uintSame (a : Word) : EqRel (.uint a) (.uint a) true
  | uintOther {a b : Word} : a ≠ b → EqRel (.uint a) (.uint b) false
  | boolSame (a : Bool) : EqRel (.bool a) (.bool a) true
  | boolOther {a b : Bool} : a ≠ b → EqRel (.bool a) (.bool b) false

mutual

inductive Eval : Env → Expr → Except Failure Value → Prop where
  | uint {ρ : Env} (n : Word) : Eval ρ (.uint n) (.ok (.uint n))
  | bool {ρ : Env} (b : Bool) : Eval ρ (.bool b) (.ok (.bool b))
  | unit {ρ : Env} : Eval ρ .unit (.ok .unit)
  | var {ρ : Env} {x : Name} {v : Value} : ρ.lookup x = some v → Eval ρ (.var x) (.ok v)
  -- Arithmetic
  | arith {ρ : Env} {op : ArithOp} {a b : Expr} {x y z : Word} :
      Eval ρ a (.ok (.uint x)) → Eval ρ b (.ok (.uint y)) → ArithRel op x y (.ok z) →
      Eval ρ (.arith op a b) (.ok (.uint z))
  | arithFail {ρ : Env} {op : ArithOp} {a b : Expr} {x y : Word} {f : Failure} :
      Eval ρ a (.ok (.uint x)) → Eval ρ b (.ok (.uint y)) → ArithRel op x y (.error f) →
      Eval ρ (.arith op a b) (.error f)
  | arithLeft {ρ : Env} {op : ArithOp} {a b : Expr} {f : Failure} :
      Eval ρ a (.error f) → Eval ρ (.arith op a b) (.error f)
  | arithRight {ρ : Env} {op : ArithOp} {a b : Expr} {x : Word} {f : Failure} :
      Eval ρ a (.ok (.uint x)) → Eval ρ b (.error f) → Eval ρ (.arith op a b) (.error f)
  -- Comparisons
  | cmpTrue {ρ : Env} {op : CmpOp} {a b : Expr} {x y : Word} :
      Eval ρ a (.ok (.uint x)) → Eval ρ b (.ok (.uint y)) → op.holds x.toNat y.toNat →
      Eval ρ (.cmp op a b) (.ok (.bool true))
  | cmpFalse {ρ : Env} {op : CmpOp} {a b : Expr} {x y : Word} :
      Eval ρ a (.ok (.uint x)) → Eval ρ b (.ok (.uint y)) → ¬ op.holds x.toNat y.toNat →
      Eval ρ (.cmp op a b) (.ok (.bool false))
  | cmpLeft {ρ : Env} {op : CmpOp} {a b : Expr} {f : Failure} :
      Eval ρ a (.error f) → Eval ρ (.cmp op a b) (.error f)
  | cmpRight {ρ : Env} {op : CmpOp} {a b : Expr} {x : Word} {f : Failure} :
      Eval ρ a (.ok (.uint x)) → Eval ρ b (.error f) → Eval ρ (.cmp op a b) (.error f)
  | eq {ρ : Env} {a b : Expr} {v w : Value} {r : Bool} :
      Eval ρ a (.ok v) → Eval ρ b (.ok w) → EqRel v w r → Eval ρ (.eq a b) (.ok (.bool r))
  | eqLeft {ρ : Env} {a b : Expr} {f : Failure} :
      Eval ρ a (.error f) → Eval ρ (.eq a b) (.error f)
  | eqRight {ρ : Env} {a b : Expr} {v : Value} {f : Failure} :
      Eval ρ a (.ok v) → Eval ρ b (.error f) → Eval ρ (.eq a b) (.error f)
  -- Boolean operators: the right side only if the left does not decide
  | not {ρ : Env} {a : Expr} {x : Bool} :
      Eval ρ a (.ok (.bool x)) → Eval ρ (.not a) (.ok (.bool (!x)))
  | notFail {ρ : Env} {a : Expr} {f : Failure} : Eval ρ a (.error f) → Eval ρ (.not a) (.error f)
  | andFalse {ρ : Env} {a b : Expr} :
      Eval ρ a (.ok (.bool false)) → Eval ρ (.and a b) (.ok (.bool false))
  | andTrue {ρ : Env} {a b : Expr} {y : Bool} :
      Eval ρ a (.ok (.bool true)) → Eval ρ b (.ok (.bool y)) → Eval ρ (.and a b) (.ok (.bool y))
  | andLeft {ρ : Env} {a b : Expr} {f : Failure} :
      Eval ρ a (.error f) → Eval ρ (.and a b) (.error f)
  | andRight {ρ : Env} {a b : Expr} {f : Failure} :
      Eval ρ a (.ok (.bool true)) → Eval ρ b (.error f) → Eval ρ (.and a b) (.error f)
  | orTrue {ρ : Env} {a b : Expr} :
      Eval ρ a (.ok (.bool true)) → Eval ρ (.or a b) (.ok (.bool true))
  | orFalse {ρ : Env} {a b : Expr} {y : Bool} :
      Eval ρ a (.ok (.bool false)) → Eval ρ b (.ok (.bool y)) → Eval ρ (.or a b) (.ok (.bool y))
  | orLeft {ρ : Env} {a b : Expr} {f : Failure} :
      Eval ρ a (.error f) → Eval ρ (.or a b) (.error f)
  | orRight {ρ : Env} {a b : Expr} {f : Failure} :
      Eval ρ a (.ok (.bool false)) → Eval ρ b (.error f) → Eval ρ (.or a b) (.error f)
  -- A conditional has the result of the branch that is chosen
  | iteTrue {ρ : Env} {c t e : Expr} {r : Except Failure Value} :
      Eval ρ c (.ok (.bool true)) → Eval ρ t r → Eval ρ (.ite c t e) r
  | iteFalse {ρ : Env} {c t e : Expr} {r : Except Failure Value} :
      Eval ρ c (.ok (.bool false)) → Eval ρ e r → Eval ρ (.ite c t e) r
  | iteFail {ρ : Env} {c t e : Expr} {f : Failure} :
      Eval ρ c (.error f) → Eval ρ (.ite c t e) (.error f)
  -- Bindings
  | letE {ρ : Env} {x : Name} {e b : Expr} {v : Value} {r : Except Failure Value} :
      Eval ρ e (.ok v) → Eval ((x, v) :: ρ) b r → Eval ρ (.letE x e b) r
  | letFail {ρ : Env} {x : Name} {e b : Expr} {f : Failure} :
      Eval ρ e (.error f) → Eval ρ (.letE x e b) (.error f)
  -- Claims, and tests
  | assertTrue {ρ : Env} {c b : Expr} {r : Except Failure Value} :
      Eval ρ c (.ok (.bool true)) → Eval ρ b r → Eval ρ (.assertE c b) r
  | assertFalse {ρ : Env} {c b : Expr} :
      Eval ρ c (.ok (.bool false)) → Eval ρ (.assertE c b) (.error .assertion)
  | assertFail {ρ : Env} {c b : Expr} {f : Failure} :
      Eval ρ c (.error f) → Eval ρ (.assertE c b) (.error f)
  | checkTrue {ρ : Env} {c b : Expr} {r : Except Failure Value} :
      Eval ρ c (.ok (.bool true)) → Eval ρ b r → Eval ρ (.checkE c b) r
  | checkFalse {ρ : Env} {c b : Expr} :
      Eval ρ c (.ok (.bool false)) → Eval ρ (.checkE c b) (.error .check)
  | checkFail {ρ : Env} {c b : Expr} {f : Failure} :
      Eval ρ c (.error f) → Eval ρ (.checkE c b) (.error f)
  -- A call: the body sees the arguments, and nothing of the caller
  | call {ρ vs : Env} {args : Fields} {b : Expr} {r : Except Failure Value} :
      EvalFields ρ args (.ok vs) → Eval vs b r → Eval ρ (.call args b) r
  | callFail {ρ : Env} {args : Fields} {b : Expr} {f : Failure} :
      EvalFields ρ args (.error f) → Eval ρ (.call args b) (.error f)
  -- Data
  | record {ρ vs : Env} {fs : Fields} :
      EvalFields ρ fs (.ok vs) → Eval ρ (.record fs) (.ok (.record vs))
  | recordFail {ρ : Env} {fs : Fields} {f : Failure} :
      EvalFields ρ fs (.error f) → Eval ρ (.record fs) (.error f)
  | proj {ρ vs : Env} {e : Expr} {f : Name} {v : Value} :
      Eval ρ e (.ok (.record vs)) → vs.lookup f = some v → Eval ρ (.proj e f) (.ok v)
  | projFail {ρ : Env} {e : Expr} {x : Name} {f : Failure} :
      Eval ρ e (.error f) → Eval ρ (.proj e x) (.error f)
  | ctor {ρ : Env} {cs : Ctx} {c : Name} {e : Expr} {v : Value} :
      Eval ρ e (.ok v) → Eval ρ (.ctor cs c e) (.ok (.data c v))
  | ctorFail {ρ : Env} {cs : Ctx} {c : Name} {e : Expr} {f : Failure} :
      Eval ρ e (.error f) → Eval ρ (.ctor cs c e) (.error f)
  | matchE {ρ : Env} {e : Expr} {arms : Arms} {v : Value} {r : Except Failure Value} :
      Eval ρ e (.ok v) → EvalArms ρ v arms r → Eval ρ (.matchE e arms) r
  | matchFail {ρ : Env} {e : Expr} {arms : Arms} {f : Failure} :
      Eval ρ e (.error f) → Eval ρ (.matchE e arms) (.error f)

inductive EvalFields : Env → Fields → Except Failure Env → Prop where
  | nil {ρ : Env} : EvalFields ρ .nil (.ok [])
  | cons {ρ vs : Env} {x : Name} {e : Expr} {fs : Fields} {v : Value} :
      Eval ρ e (.ok v) → EvalFields ρ fs (.ok vs) → EvalFields ρ (.cons x e fs) (.ok ((x, v) :: vs))
  | head {ρ : Env} {x : Name} {e : Expr} {fs : Fields} {f : Failure} :
      Eval ρ e (.error f) → EvalFields ρ (.cons x e fs) (.error f)
  | tail {ρ : Env} {x : Name} {e : Expr} {fs : Fields} {v : Value} {f : Failure} :
      Eval ρ e (.ok v) → EvalFields ρ fs (.error f) → EvalFields ρ (.cons x e fs) (.error f)

/-- The first arm whose pattern matches, and whose guard holds. There is no
rule for the case that no arm is left. -/
inductive EvalArms : Env → Value → Arms → Except Failure Value → Prop where
  | take {ρ δ : Env} {v : Value} {p : Pat} {g b : Expr} {rest : Arms} {r : Except Failure Value} :
      p.matches v = some δ → Eval (δ ++ ρ) g (.ok (.bool true)) → Eval (δ ++ ρ) b r →
      EvalArms ρ v (.cons p g b rest) r
  | guardFail {ρ δ : Env} {v : Value} {p : Pat} {g b : Expr} {rest : Arms} {f : Failure} :
      p.matches v = some δ → Eval (δ ++ ρ) g (.error f) → EvalArms ρ v (.cons p g b rest) (.error f)
  | guardFalse {ρ δ : Env} {v : Value} {p : Pat} {g b : Expr} {rest : Arms}
      {r : Except Failure Value} :
      p.matches v = some δ → Eval (δ ++ ρ) g (.ok (.bool false)) → EvalArms ρ v rest r →
      EvalArms ρ v (.cons p g b rest) r
  | skip {ρ : Env} {v : Value} {p : Pat} {g b : Expr} {rest : Arms} {r : Except Failure Value} :
      p.matches v = none → EvalArms ρ v rest r → EvalArms ρ v (.cons p g b rest) r

end

end Verum
