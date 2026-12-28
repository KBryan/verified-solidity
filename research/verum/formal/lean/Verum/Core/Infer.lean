import Verum.Core.Types

/-!
# A type checker

It lets a test, or a proof about a program, find a typing derivation by
running a function. `infer_sound` proves that it is right to accept.
-/

namespace Verum

mutual

def Ty.same : Ty → Ty → Bool
  | .uint, .uint | .bool, .bool | .unit, .unit => true
  | .record r, .record s | .data r, .data s => Ty.sameAll r s
  | _, _ => false

def Ty.sameAll : Ctx → Ctx → Bool
  | [], [] => true
  | (x, τ) :: r, (y, σ) :: s => x == y && (τ.same σ && Ty.sameAll r s)
  | _, _ => false

end

mutual

def Expr.infer (Γ : Ctx) : Expr → Option Ty
  | .uint _ => some .uint
  | .bool _ => some .bool
  | .unit => some .unit
  | .var x => Γ.lookup x
  | .arith _ a b =>
    match a.infer Γ, b.infer Γ with
    | some .uint, some .uint => some .uint
    | _, _ => none
  | .cmp _ a b =>
    match a.infer Γ, b.infer Γ with
    | some .uint, some .uint => some .bool
    | _, _ => none
  | .eq a b =>
    match a.infer Γ, b.infer Γ with
    | some .uint, some .uint | some .bool, some .bool => some .bool
    | _, _ => none
  | .not a =>
    match a.infer Γ with
    | some .bool => some .bool
    | _ => none
  | .and a b | .or a b =>
    match a.infer Γ, b.infer Γ with
    | some .bool, some .bool => some .bool
    | _, _ => none
  | .ite c t e =>
    match c.infer Γ, t.infer Γ, e.infer Γ with
    | some .bool, some τ, some σ => if τ.same σ then some τ else none
    | _, _, _ => none
  | .letE x e b =>
    match Γ.lookup x, e.infer Γ with
    | none, some τ => b.infer ((x, τ) :: Γ)
    | _, _ => none
  | .assertE c b | .checkE c b =>
    match c.infer Γ with
    | some .bool => b.infer Γ
    | _ => none
  | .call args b =>
    match args.infer Γ with
    | some Δ => if (Δ.map Prod.fst).Nodup then b.infer Δ else none
    | none => none
  | .record fs =>
    match fs.infer Γ with
    | some r => if (r.map Prod.fst).Nodup then some (.record r) else none
    | none => none
  | .proj e f =>
    match e.infer Γ with
    | some (.record r) => r.lookup f
    | _ => none
  | .ctor cs c e =>
    match cs.lookup c, e.infer Γ with
    | some τ, some σ => if τ.same σ then some (.data cs) else none
    | _, _ => none
  | .matchE e arms =>
    match e.infer Γ with
    | some τ => if arms.cover τ then arms.infer Γ τ else none
    | none => none

def Fields.infer (Γ : Ctx) : Fields → Option Ctx
  | .nil => some []
  | .cons x e fs =>
    match e.infer Γ, fs.infer Γ with
    | some τ, some r => some ((x, τ) :: r)
    | _, _ => none

/-- The type of the arms: that of the first one, which the others must have. -/
def Arms.infer (Γ : Ctx) (τ : Ty) : Arms → Option Ty
  | .nil => none
  | .cons p g b rest =>
    match p.types τ with
    | none => none
    | some Δ =>
      if Fresh Δ Γ then
        match g.infer (Δ ++ Γ), b.infer (Δ ++ Γ) with
        | some .bool, some σ =>
          match rest with
          | .nil => some σ
          | .cons .. =>
            match rest.infer Γ τ with
            | some σ' => if σ.same σ' then some σ else none
            | none => none
        | _, _ => none
      else none

end

/-- Whether a function has the type that it is declared with. -/
def Fn.check (f : Fn) : Bool :=
  decide (f.params.map Prod.fst).Nodup &&
  match f.body.infer f.params with
  | some τ => τ.same f.result
  | none => false

mutual

/-- Each `match` in the expression has an arm. -/
def Expr.armed : Expr → Bool
  | .uint _ | .bool _ | .unit | .var _ => true
  | .arith _ a b | .cmp _ a b | .eq a b | .and a b | .or a b | .letE _ a b
  | .assertE a b | .checkE a b => a.armed && b.armed
  | .not a | .proj a _ | .ctor _ _ a => a.armed
  | .ite c t e => c.armed && (t.armed && e.armed)
  | .call args b => args.armed && b.armed
  | .record fs => fs.armed
  | .matchE _ .nil => false
  | .matchE e (.cons p g b rest) => e.armed && (Arms.cons p g b rest).armed

def Fields.armed : Fields → Bool
  | .nil => true
  | .cons _ e fs => e.armed && fs.armed

/-- The same for the expressions in arms, of which there may be none. -/
def Arms.armed : Arms → Bool
  | .nil => true
  | .cons _ g b rest => g.armed && (b.armed && rest.armed)

end

end Verum
