import Verum.Core.Infer
import Verum.Core.Semantics
import Verum.Compiler.Lowering

/-!
# What the principal theorems say

The proofs are elsewhere, in `Verum/`. `lake comparator` checks that the
theorems there have these statements, and rest on no axiom but three standard
ones: see `comparator.json` and `scripts/check-verum-lean.sh`. So a theorem
cannot come to say less without a change to this file, which is what a reviewer
has to read. Each `sorry` here stands for a proof that is there. Nothing
imports this file.

Predicates such as `Observes` are written out here again, because a theorem also
says less if one of its words does. They must be the same as those in the
proofs. The language itself, `Verum/Core`, and the compiler, `Lowering` and
`Target`, are imported, with the tests `armed` and `supported`: a change there is not noticed
here. The fixtures are the check for the language.
-/

namespace Verum

open Target

/-! ## Arithmetic and evaluation -/

/-- Checked arithmetic on words is arithmetic on natural numbers, or fails. -/
theorem arith_iff {op : ArithOp} {x y : Word} {r : Except Failure Word} :
    ArithRel op x y r ↔ op.eval x y = r := sorry

/-- The evaluator computes the relation. -/
theorem eval_iff {ρ : Env} {e : Expr} {r : Except Failure Value} :
    Eval ρ e r ↔ eval ρ e = embed r := sorry

theorem eval_deterministic {ρ : Env} {e : Expr} {r₁ r₂ : Except Failure Value}
    (h₁ : Eval ρ e r₁) (h₂ : Eval ρ e r₂) : r₁ = r₂ := sorry

/-! ## Types -/

theorem type_preservation {Γ : Ctx} {ρ : Env} {e : Expr} {τ : Ty} {v : Value}
    (ht : HasTy Γ e τ) (hρ : Conforms ρ Γ) (h : Eval ρ e (.ok v)) : HasV v τ := sorry

/-- An expression with a type is never stuck. -/
theorem progress {Γ : Ctx} {ρ : Env} {e : Expr} {τ : Ty}
    (ht : HasTy Γ e τ) (hρ : Conforms ρ Γ) :
    (∃ v, Eval ρ e (.ok v) ∧ HasV v τ) ∨ ∃ f, Eval ρ e (.error f) := sorry

/-- The type checker accepts just what has a type, if each `match` has an arm. -/
theorem infer_iff {Γ : Ctx} {e : Expr} {τ : Ty} (h : e.armed = true) :
    e.infer Γ = some τ ↔ HasTy Γ e τ := sorry

/-! ## The research compiler, which is not `reachc` -/

inductive Represents : Value → Word → Prop where
  | uint (n : Word) : Represents (.uint n) n
  | bool (b : Bool) : Represents (.bool b) (ofBool b)
  | unit : Represents .unit 0

def Matches (Δ : Layout) (ρ : Env) (s : Stack) : Prop :=
  ∀ x v, ρ.lookup x = some v → ∃ i w, Δ.slot x = some i ∧ s[i]? = some w ∧ Represents v w

def Observes (s : Stack) : Except Failure Value → Except Halt Stack → Prop
  | .ok v, out => ∃ w, Represents v w ∧ out = .ok (w :: s)
  | .error f, out => out = .error (.revert f.code)

/-- With tests, the code does what the source says: values and failures. -/
theorem compile_correct {e : Expr} {Δ : Layout} {ρ : Env} {s : Stack} {c : Code}
    {r : Except Failure Value} (hc : compile .guarded Δ e = some c) (hm : Matches Δ ρ s)
    (he : Eval ρ e r) : Observes s r (run c s) := sorry

def Holds (ρ : Env) (e : Expr) : Prop :=
  ∀ f, eval ρ e = .error (.fail f) → f.classify = .refusal

/-- Without tests too, if no obligation fails. -/
theorem compile_erased_correct {e : Expr} {Δ : Layout} {ρ : Env} {s : Stack} {c : Code}
    {r : Except Failure Value} (hc : compile .erased Δ e = some c) (hm : Matches Δ ρ s)
    (ok : Holds ρ e) (he : Eval ρ e r) : Observes s r (run c s) := sorry

def Verified (Γ : Ctx) (e : Expr) : Prop := ∀ ρ, Conforms ρ Γ → Holds ρ e

/-- For a verified expression the tests make no difference. -/
theorem verified_erasure {e : Expr} {Γ : Ctx} {τ : Ty} {Δ : Layout} {ρ : Env} {s : Stack}
    {c c' : Code} (hv : Verified Γ e) (ht : HasTy Γ e τ) (hρ : Conforms ρ Γ)
    (hc : compile .erased Δ e = some c) (hc' : compile .guarded Δ e = some c')
    (hm : Matches Δ ρ s) : run c s = run c' s := sorry

/-- The hypothesis is needed. -/
theorem erasure_needs_verification :
    ∃ e c, compile .erased [] e = some c ∧ Eval [] e (.error .underflow) ∧
      run c [] = .ok [BitVec.ofNat 256 uintMax] := sorry

def Fn.layout (f : Fn) : Layout := (f.params.map Prod.fst).reverse.map some

/-- What two tests of a function establish for all of its arguments. -/
theorem Fn.check_correct {f : Fn} (hf : f.check = true) (hs : f.body.supported = true) :
    ∃ c, compile .guarded f.layout f.body = some c ∧
      ∀ ρ s, Conforms ρ f.params → Matches f.layout ρ s →
        ∃ r, Eval ρ f.body r ∧ (∀ r', Eval ρ f.body r' → r' = r) ∧ Observes s r (run c s) := sorry

end Verum
