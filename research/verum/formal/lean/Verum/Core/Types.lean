import Verum.Core.Values

/-!
# Typing: `Γ ⊢ e : τ`

`HasTy Γ e τ` is the judgement. `Expr.infer` is a type checker, which
`infer_sound` (in `Verum.Proofs.TypeChecker`) proves to give only types that
the judgement allows.
-/

namespace Verum

/-- The types whose values this model compares with `==`. Verum compares
values of any type, if both have the same one. -/
def Ty.isBase : Ty → Bool
  | .uint | .bool => true
  | _ => false

/-- Verum refuses to bind a name that is bound already. -/
def Fresh (Δ Γ : Ctx) : Prop :=
  (Δ.map Prod.fst).Nodup ∧ ∀ x ∈ Δ.map Prod.fst, Γ.lookup x = none

instance (Δ Γ : Ctx) : Decidable (Fresh Δ Γ) := by unfold Fresh; infer_instance

mutual

inductive HasTy : Ctx → Expr → Ty → Prop where
  | uint {Γ : Ctx} (n : Word) : HasTy Γ (.uint n) .uint
  | bool {Γ : Ctx} (b : Bool) : HasTy Γ (.bool b) .bool
  | unit {Γ : Ctx} : HasTy Γ .unit .unit
  | var {Γ : Ctx} {x : Name} {τ : Ty} : Γ.lookup x = some τ → HasTy Γ (.var x) τ
  | arith {Γ : Ctx} {op : ArithOp} {a b : Expr} :
      HasTy Γ a .uint → HasTy Γ b .uint → HasTy Γ (.arith op a b) .uint
  | cmp {Γ : Ctx} {op : CmpOp} {a b : Expr} :
      HasTy Γ a .uint → HasTy Γ b .uint → HasTy Γ (.cmp op a b) .bool
  | eq {Γ : Ctx} {a b : Expr} {τ : Ty} :
      τ.isBase = true → HasTy Γ a τ → HasTy Γ b τ → HasTy Γ (.eq a b) .bool
  | not {Γ : Ctx} {a : Expr} : HasTy Γ a .bool → HasTy Γ (.not a) .bool
  | and {Γ : Ctx} {a b : Expr} :
      HasTy Γ a .bool → HasTy Γ b .bool → HasTy Γ (.and a b) .bool
  | or {Γ : Ctx} {a b : Expr} :
      HasTy Γ a .bool → HasTy Γ b .bool → HasTy Γ (.or a b) .bool
  | ite {Γ : Ctx} {c t e : Expr} {τ : Ty} :
      HasTy Γ c .bool → HasTy Γ t τ → HasTy Γ e τ → HasTy Γ (.ite c t e) τ
  | letE {Γ : Ctx} {x : Name} {e b : Expr} {τ σ : Ty} :
      Γ.lookup x = none → HasTy Γ e τ → HasTy ((x, τ) :: Γ) b σ → HasTy Γ (.letE x e b) σ
  | assertE {Γ : Ctx} {c b : Expr} {τ : Ty} :
      HasTy Γ c .bool → HasTy Γ b τ → HasTy Γ (.assertE c b) τ
  | checkE {Γ : Ctx} {c b : Expr} {τ : Ty} :
      HasTy Γ c .bool → HasTy Γ b τ → HasTy Γ (.checkE c b) τ
  | call {Γ Δ : Ctx} {args : Fields} {b : Expr} {τ : Ty} :
      HasTys Γ args Δ → (Δ.map Prod.fst).Nodup → HasTy Δ b τ → HasTy Γ (.call args b) τ
  | record {Γ r : Ctx} {fs : Fields} :
      HasTys Γ fs r → (r.map Prod.fst).Nodup → HasTy Γ (.record fs) (.record r)
  | proj {Γ r : Ctx} {e : Expr} {f : Name} {τ : Ty} :
      HasTy Γ e (.record r) → r.lookup f = some τ → HasTy Γ (.proj e f) τ
  | ctor {Γ cs : Ctx} {c : Name} {e : Expr} {τ : Ty} :
      cs.lookup c = some τ → HasTy Γ e τ → HasTy Γ (.ctor cs c e) (.data cs)
  | matchE {Γ : Ctx} {e : Expr} {arms : Arms} {τ σ : Ty} :
      HasTy Γ e τ → arms.cover τ = true → HasArms Γ τ arms σ → HasTy Γ (.matchE e arms) σ

inductive HasTys : Ctx → Fields → Ctx → Prop where
  | nil {Γ : Ctx} : HasTys Γ .nil []
  | cons {Γ r : Ctx} {x : Name} {e : Expr} {fs : Fields} {τ : Ty} :
      HasTy Γ e τ → HasTys Γ fs r → HasTys Γ (.cons x e fs) ((x, τ) :: r)

/-- Each arm, for a value of type `τ`, has a result of type `σ`. -/
inductive HasArms : Ctx → Ty → Arms → Ty → Prop where
  | nil {Γ : Ctx} {τ σ : Ty} : HasArms Γ τ .nil σ
  | cons {Γ Δ : Ctx} {τ σ : Ty} {p : Pat} {g b : Expr} {rest : Arms} :
      p.types τ = some Δ → Fresh Δ Γ →
      HasTy (Δ ++ Γ) g .bool → HasTy (Δ ++ Γ) b σ → HasArms Γ τ rest σ →
      HasArms Γ τ (.cons p g b rest) σ

end

/-- A function has the type that it is declared with. -/
def Fn.WellTyped (f : Fn) : Prop :=
  (f.params.map Prod.fst).Nodup ∧ HasTy f.params f.body f.result

end Verum
