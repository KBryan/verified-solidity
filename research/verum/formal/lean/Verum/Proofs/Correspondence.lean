import Verum.Core.Semantics
import Verum.Proofs.Arithmetic

/-!
# The evaluator and the inductive semantics agree
-/

namespace Verum

theorem CmpOp.eval_iff (op : CmpOp) (x y : Word) :
    op.eval x y = true ↔ op.holds x.toNat y.toNat := by
  cases op <;> simp [CmpOp.eval, CmpOp.holds]

theorem eqRel_iff {v w : Value} {r : Bool} : EqRel v w r ↔ v.equal w = some r := by
  constructor
  · intro h
    cases h <;> simp_all [Value.equal]
  · intro h
    cases v <;> cases w <;> simp only [Value.equal, Option.some.injEq, reduceCtorEq] at h
    · rename_i a b
      by_cases e : a = b
      · subst e; simp at h; subst h; exact .uintSame a
      · simp [e] at h; subst h; exact .uintOther e
    · rename_i a b
      by_cases e : a = b
      · subst e; simp at h; subst h; exact .boolSame a
      · simp [e] at h; subst h; exact .boolOther e

mutual

/-- Everything that the relation says, the evaluator computes. -/
theorem eval_complete {ρ : Env} {e : Expr} {r : Except Failure Value} :
    Eval ρ e r → eval ρ e = embed r
  | .uint _ | .bool _ | .unit => rfl
  | .var h => by simp [eval, h]
  | .arith ha hb h | .arithFail ha hb h => by
    simp [eval, eval_complete ha, eval_complete hb, arith_iff.mp h]
  | .arithLeft ha | .cmpLeft ha | .eqLeft ha | .notFail ha | .andLeft ha | .orLeft ha
  | .iteFail ha | .letFail ha | .assertFail ha | .checkFail ha | .projFail ha
  | .ctorFail ha | .matchFail ha => by simp [eval, eval_complete ha]
  | .arithRight ha hb | .cmpRight ha hb | .eqRight ha hb | .andRight ha hb | .orRight ha hb => by
    simp [eval, eval_complete ha, eval_complete hb]
  | .cmpTrue ha hb h => by
    simp [eval, eval_complete ha, eval_complete hb, (CmpOp.eval_iff _ _ _).mpr h]
  | .cmpFalse (op := op) (x := x) (y := y) ha hb h => by
    have : op.eval x y = false := by
      rw [← Bool.not_eq_true, CmpOp.eval_iff]; exact h
    simp [eval, eval_complete ha, eval_complete hb, this]
  | .eq ha hb h => by simp [eval, eval_complete ha, eval_complete hb, eqRel_iff.mp h]
  | .not ha | .andFalse ha | .orTrue ha | .assertFalse ha | .checkFalse ha | .ctor ha => by
    simp [eval, eval_complete ha]
  | .andTrue ha hb | .orFalse ha hb | .iteTrue ha hb | .iteFalse ha hb | .letE ha hb
  | .assertTrue ha hb | .checkTrue ha hb => by simp [eval, eval_complete ha, eval_complete hb]
  | .call ha hb => by simp [eval, evalFields_complete ha, eval_complete hb]
  | .callFail ha | .record ha | .recordFail ha => by simp [eval, evalFields_complete ha]
  | .proj ha h => by simp [eval, eval_complete ha, h]
  | .matchE ha hb => by simp [eval, eval_complete ha, evalArms_complete hb]

theorem evalFields_complete {ρ : Env} {fs : Fields} {r : Except Failure Env} :
    EvalFields ρ fs r → evalFields ρ fs = embed r
  | .nil => rfl
  | .cons ha hb | .tail ha hb => by simp [evalFields, eval_complete ha, evalFields_complete hb]
  | .head ha => by simp [evalFields, eval_complete ha]

theorem evalArms_complete {ρ : Env} {v : Value} {arms : Arms} {r : Except Failure Value} :
    EvalArms ρ v arms r → evalArms ρ v arms = embed r
  | .take h hg hb => by simp [evalArms, h, eval_complete hg, eval_complete hb]
  | .guardFail h hg => by simp [evalArms, h, eval_complete hg]
  | .guardFalse h hg hr => by simp [evalArms, h, eval_complete hg, evalArms_complete hr]
  | .skip h hr => by simp [evalArms, h, evalArms_complete hr]

end

/-- `P` holds of what the evaluator gave, unless it is stuck. -/
def Agrees {α : Type} (P : Except Failure α → Prop) : Except Stop α → Prop
  | .ok v => P (.ok v)
  | .error (.fail f) => P (.error f)
  | .error .stuck => True

theorem Agrees.imp {α : Type} {P Q : Except Failure α → Prop} {x : Except Stop α}
    (h : Agrees P x) (k : ∀ r, P r → Q r) : Agrees Q x :=
  match x, h with
  | .ok _, h => k _ h
  | .error (.fail _), h => k _ h
  | .error .stuck, _ => trivial

mutual

theorem eval_agrees (ρ : Env) : (e : Expr) → Agrees (Eval ρ e) (eval ρ e)
  | .uint n => .uint n
  | .bool b => .bool b
  | .unit => .unit
  | .var x => by
    unfold eval
    split
    · exact .var ‹_›
    · trivial
  | .arith op a b => by
    have ha := eval_agrees ρ a
    have hb := eval_agrees ρ b
    unfold eval
    split
    · rename_i s h; rw [h] at ha
      cases s with
      | fail f => exact .arithLeft ha
      | stuck => trivial
    · rename_i x h; rw [h] at ha
      split
      · rename_i s h; rw [h] at hb
        cases s with
        | fail f => exact .arithRight ha hb
        | stuck => trivial
      · rename_i y h; rw [h] at hb
        have hr := arith_sound op x y
        split
        · rename_i h; rw [h] at hr; exact .arith ha hb hr
        · rename_i h; rw [h] at hr; exact .arithFail ha hb hr
      · trivial
    · trivial
  | .cmp op a b => by
    have ha := eval_agrees ρ a
    have hb := eval_agrees ρ b
    unfold eval
    split
    · rename_i s h; rw [h] at ha
      cases s with
      | fail f => exact .cmpLeft ha
      | stuck => trivial
    · rename_i x h; rw [h] at ha
      split
      · rename_i s h; rw [h] at hb
        cases s with
        | fail f => exact .cmpRight ha hb
        | stuck => trivial
      · rename_i y h; rw [h] at hb
        cases hr : op.eval x y with
        | true => exact .cmpTrue ha hb ((CmpOp.eval_iff _ _ _).mp hr)
        | false =>
          refine .cmpFalse ha hb fun k => ?_
          rw [(CmpOp.eval_iff _ _ _).mpr k] at hr
          cases hr
      · trivial
    · trivial
  | .eq a b => by
    have ha := eval_agrees ρ a
    have hb := eval_agrees ρ b
    unfold eval
    split
    · rename_i s h; rw [h] at ha
      cases s with
      | fail f => exact .eqLeft ha
      | stuck => trivial
    · rename_i x h; rw [h] at ha
      split
      · rename_i s h; rw [h] at hb
        cases s with
        | fail f => exact .eqRight ha hb
        | stuck => trivial
      · rename_i y h; rw [h] at hb
        split
        · exact .eq ha hb (eqRel_iff.mpr ‹_›)
        · trivial
  | .not a => by
    have ha := eval_agrees ρ a
    unfold eval
    split
    · rename_i s h; rw [h] at ha
      cases s with
      | fail f => exact .notFail ha
      | stuck => trivial
    · rename_i x h; rw [h] at ha; exact .not ha
    · trivial
  | .and a b => by
    have ha := eval_agrees ρ a
    have hb := eval_agrees ρ b
    unfold eval
    split
    · rename_i s h; rw [h] at ha
      cases s with
      | fail f => exact .andLeft ha
      | stuck => trivial
    · rename_i h; rw [h] at ha; exact .andFalse ha
    · rename_i h; rw [h] at ha
      split
      · rename_i s h; rw [h] at hb
        cases s with
        | fail f => exact .andRight ha hb
        | stuck => trivial
      · rename_i y h; rw [h] at hb; exact .andTrue ha hb
      · trivial
    · trivial
  | .or a b => by
    have ha := eval_agrees ρ a
    have hb := eval_agrees ρ b
    unfold eval
    split
    · rename_i s h; rw [h] at ha
      cases s with
      | fail f => exact .orLeft ha
      | stuck => trivial
    · rename_i h; rw [h] at ha; exact .orTrue ha
    · rename_i h; rw [h] at ha
      split
      · rename_i s h; rw [h] at hb
        cases s with
        | fail f => exact .orRight ha hb
        | stuck => trivial
      · rename_i y h; rw [h] at hb; exact .orFalse ha hb
      · trivial
    · trivial
  | .ite c t e => by
    have hc := eval_agrees ρ c
    unfold eval
    split
    · rename_i s h; rw [h] at hc
      cases s with
      | fail f => exact .iteFail hc
      | stuck => trivial
    · rename_i h; rw [h] at hc
      exact (eval_agrees ρ t).imp fun _ => .iteTrue hc
    · rename_i h; rw [h] at hc
      exact (eval_agrees ρ e).imp fun _ => .iteFalse hc
    · trivial
  | .letE x e b => by
    have he := eval_agrees ρ e
    unfold eval
    split
    · rename_i s h; rw [h] at he
      cases s with
      | fail f => exact .letFail he
      | stuck => trivial
    · rename_i v h; rw [h] at he
      exact (eval_agrees _ b).imp fun _ => .letE he
  | .assertE c b => by
    have hc := eval_agrees ρ c
    unfold eval
    split
    · rename_i s h; rw [h] at hc
      cases s with
      | fail f => exact .assertFail hc
      | stuck => trivial
    · rename_i h; rw [h] at hc
      exact (eval_agrees ρ b).imp fun _ => .assertTrue hc
    · rename_i h; rw [h] at hc; exact .assertFalse hc
    · trivial
  | .checkE c b => by
    have hc := eval_agrees ρ c
    unfold eval
    split
    · rename_i s h; rw [h] at hc
      cases s with
      | fail f => exact .checkFail hc
      | stuck => trivial
    · rename_i h; rw [h] at hc
      exact (eval_agrees ρ b).imp fun _ => .checkTrue hc
    · rename_i h; rw [h] at hc; exact .checkFalse hc
    · trivial
  | .call args b => by
    have ha := evalFields_agrees ρ args
    unfold eval
    split
    · rename_i s h; rw [h] at ha
      cases s with
      | fail f => exact .callFail ha
      | stuck => trivial
    · rename_i vs h; rw [h] at ha
      exact (eval_agrees vs b).imp fun _ => .call ha
  | .record fs => by
    have ha := evalFields_agrees ρ fs
    unfold eval
    split
    · rename_i s h; rw [h] at ha
      cases s with
      | fail f => exact .recordFail ha
      | stuck => trivial
    · rename_i vs h; rw [h] at ha; exact .record ha
  | .proj e f => by
    have he := eval_agrees ρ e
    unfold eval
    split
    · rename_i s h; rw [h] at he
      cases s with
      | fail f => exact .projFail he
      | stuck => trivial
    · rename_i vs h; rw [h] at he
      split
      · exact .proj he ‹_›
      · trivial
    · trivial
  | .ctor cs c e => by
    have he := eval_agrees ρ e
    unfold eval
    split
    · rename_i s h; rw [h] at he
      cases s with
      | fail f => exact .ctorFail he
      | stuck => trivial
    · rename_i vs h; rw [h] at he; exact .ctor he
  | .matchE e arms => by
    have he := eval_agrees ρ e
    unfold eval
    split
    · rename_i s h; rw [h] at he
      cases s with
      | fail f => exact .matchFail he
      | stuck => trivial
    · rename_i v h; rw [h] at he
      exact (evalArms_agrees ρ v arms).imp fun _ => .matchE he

theorem evalFields_agrees (ρ : Env) : (fs : Fields) → Agrees (EvalFields ρ fs) (evalFields ρ fs)
  | .nil => .nil
  | .cons x e fs => by
    have he := eval_agrees ρ e
    have hs := evalFields_agrees ρ fs
    unfold evalFields
    split
    · rename_i s h; rw [h] at he
      cases s with
      | fail f => exact .head he
      | stuck => trivial
    · rename_i v h; rw [h] at he
      split
      · rename_i s h; rw [h] at hs
        cases s with
        | fail f => exact .tail he hs
        | stuck => trivial
      · rename_i vs h; rw [h] at hs; exact .cons he hs

theorem evalArms_agrees (ρ : Env) (v : Value) :
    (arms : Arms) → Agrees (EvalArms ρ v arms) (evalArms ρ v arms)
  | .nil => trivial
  | .cons p g b rest => by
    have hr := evalArms_agrees ρ v rest
    unfold evalArms
    split
    · exact hr.imp fun _ => .skip ‹_›
    · rename_i δ hm
      have hg := eval_agrees (δ ++ ρ) g
      split
      · rename_i s h; rw [h] at hg
        cases s with
        | fail f => exact .guardFail hm hg
        | stuck => trivial
      · rename_i h; rw [h] at hg
        exact (eval_agrees (δ ++ ρ) b).imp fun _ => .take hm hg
      · rename_i h; rw [h] at hg
        exact hr.imp fun _ => .guardFalse hm hg
      · trivial

end

/-- **Soundness**: a value or a classified failure that the evaluator computes
is one that the relation derives. -/
theorem eval_sound {ρ : Env} {e : Expr} {r : Except Failure Value}
    (h : eval ρ e = embed r) : Eval ρ e r := by
  have := eval_agrees ρ e
  rw [h] at this
  cases r <;> exact this

/-- **Correspondence** of the executable and the inductive semantics. -/
theorem eval_iff {ρ : Env} {e : Expr} {r : Except Failure Value} :
    Eval ρ e r ↔ eval ρ e = embed r := ⟨eval_complete, eval_sound⟩

/-- The evaluator is stuck exactly where the relation has no result. -/
theorem stuck_iff {ρ : Env} {e : Expr} : eval ρ e = .error .stuck ↔ ¬ ∃ r, Eval ρ e r := by
  constructor
  · intro h ⟨r, hr⟩
    rw [eval_complete hr] at h
    cases r <;> cases h
  · intro h
    have := eval_agrees ρ e
    match k : eval ρ e with
    | .error .stuck => rfl
    | .ok v => rw [k] at this; exact absurd ⟨_, this⟩ h
    | .error (.fail f) => rw [k] at this; exact absurd ⟨_, this⟩ h

end Verum
