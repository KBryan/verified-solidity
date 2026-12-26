import Verum.Core.Infer

/-!
# The type checker accepts only well-typed expressions
-/

namespace Verum

mutual

theorem Ty.same_eq : (τ σ : Ty) → τ.same σ = true → τ = σ
  | .uint, .uint, _ | .bool, .bool, _ | .unit, .unit, _ => rfl
  | .record r, .record s, h | .data r, .data s, h => by
    rw [Ty.sameAll_eq r s (by simpa [Ty.same] using h)]
  | .uint, .bool, h | .uint, .unit, h | .uint, .record _, h | .uint, .data _, h
  | .bool, .uint, h | .bool, .unit, h | .bool, .record _, h | .bool, .data _, h
  | .unit, .uint, h | .unit, .bool, h | .unit, .record _, h | .unit, .data _, h
  | .record _, .uint, h | .record _, .bool, h | .record _, .unit, h | .record _, .data _, h
  | .data _, .uint, h | .data _, .bool, h | .data _, .unit, h | .data _, .record _, h => by
    simp [Ty.same] at h

theorem Ty.sameAll_eq : (r s : Ctx) → Ty.sameAll r s = true → r = s
  | [], [], _ => rfl
  | (x, τ) :: r, (y, σ) :: s, h => by
    simp only [Ty.sameAll, Bool.and_eq_true] at h
    rw [eq_of_beq h.1, Ty.same_eq τ σ h.2.1, Ty.sameAll_eq r s h.2.2]
  | [], _ :: _, h | _ :: _, [], h => by simp [Ty.sameAll] at h

end

mutual

theorem infer_sound {Γ : Ctx} : (e : Expr) → {τ : Ty} → e.infer Γ = some τ → HasTy Γ e τ
  | .uint _, _, h => by cases h; exact .uint _
  | .bool _, _, h => by cases h; exact .bool _
  | .unit, _, h => by cases h; exact .unit
  | .var _, _, h => .var h
  | .arith _ a b, _, h => by
    unfold Expr.infer at h
    split at h
    · cases h; exact .arith (infer_sound a ‹_›) (infer_sound b ‹_›)
    · cases h
  | .cmp _ a b, _, h => by
    unfold Expr.infer at h
    split at h
    · cases h; exact .cmp (infer_sound a ‹_›) (infer_sound b ‹_›)
    · cases h
  | .eq a b, _, h => by
    unfold Expr.infer at h
    split at h
    · cases h; exact .eq (τ := .uint) rfl (infer_sound a ‹_›) (infer_sound b ‹_›)
    · cases h; exact .eq (τ := .bool) rfl (infer_sound a ‹_›) (infer_sound b ‹_›)
    · cases h
  | .not a, _, h => by
    unfold Expr.infer at h
    split at h
    · cases h; exact .not (infer_sound a ‹_›)
    · cases h
  | .and a b, _, h => by
    unfold Expr.infer at h
    split at h
    · cases h; exact .and (infer_sound a ‹_›) (infer_sound b ‹_›)
    · cases h
  | .or a b, _, h => by
    unfold Expr.infer at h
    split at h
    · cases h; exact .or (infer_sound a ‹_›) (infer_sound b ‹_›)
    · cases h
  | .ite c t e, _, h => by
    unfold Expr.infer at h
    split at h
    · rename_i hc ht he
      split at h
      · rename_i k
        cases h
        have k := Ty.same_eq _ _ k
        subst k
        exact .ite (infer_sound c hc) (infer_sound t ht) (infer_sound e he)
      · cases h
    · cases h
  | .letE x e b, _, h => by
    unfold Expr.infer at h
    split at h
    · exact .letE ‹_› (infer_sound e ‹_›) (infer_sound b h)
    · cases h
  | .assertE c b, _, h => by
    unfold Expr.infer at h
    split at h
    · exact .assertE (infer_sound c ‹_›) (infer_sound b h)
    · cases h
  | .checkE c b, _, h => by
    unfold Expr.infer at h
    split at h
    · exact .checkE (infer_sound c ‹_›) (infer_sound b h)
    · cases h
  | .call args b, _, h => by
    unfold Expr.infer at h
    split at h
    · split at h
      · exact .call (inferFields_sound args ‹_›) ‹_› (infer_sound b h)
      · cases h
    · cases h
  | .record fs, _, h => by
    unfold Expr.infer at h
    split at h
    · split at h
      · cases h; exact .record (inferFields_sound fs ‹_›) ‹_›
      · cases h
    · cases h
  | .proj e f, _, h => by
    unfold Expr.infer at h
    split at h
    · exact .proj (infer_sound e ‹_›) h
    · cases h
  | .ctor cs c e, _, h => by
    unfold Expr.infer at h
    split at h
    · rename_i hc he
      split at h
      · rename_i k
        cases h
        have k := Ty.same_eq _ _ k
        subst k
        exact .ctor hc (infer_sound e he)
      · cases h
    · cases h
  | .matchE e arms, _, h => by
    unfold Expr.infer at h
    split at h
    · split at h
      · exact .matchE (infer_sound e ‹_›) ‹_› (inferArms_sound arms h)
      · cases h
    · cases h

theorem inferFields_sound {Γ : Ctx} :
    (fs : Fields) → {r : Ctx} → fs.infer Γ = some r → HasTys Γ fs r
  | .nil, _, h => by cases h; exact .nil
  | .cons x e fs, _, h => by
    unfold Fields.infer at h
    split at h
    · cases h; exact .cons (infer_sound e ‹_›) (inferFields_sound fs ‹_›)
    · cases h

theorem inferArms_sound {Γ : Ctx} {τ : Ty} :
    (arms : Arms) → {σ : Ty} → arms.infer Γ τ = some σ → HasArms Γ τ arms σ
  | .nil, _, h => by cases h
  | .cons p g b rest, _, h => by
    unfold Arms.infer at h
    split at h
    · cases h
    rename_i Δ ht
    split at h
    · rename_i hf
      split at h
      · rename_i hg hb
        split at h
        · cases h
          exact .cons ht hf (infer_sound g hg) (infer_sound b hb) .nil
        · split at h
          · rename_i hr
            split at h
            · rename_i k
              cases h
              have k := Ty.same_eq _ _ k
              subst k
              exact .cons ht hf (infer_sound g hg) (infer_sound b hb) (inferArms_sound _ hr)
            · cases h
          · cases h
      · cases h
    · cases h

end

theorem Fn.check_sound {f : Fn} (h : f.check = true) : f.WellTyped := by
  simp only [Fn.check, Bool.and_eq_true, decide_eq_true_eq] at h
  refine ⟨h.1, ?_⟩
  have h := h.2
  split at h
  · rename_i τ k
    rw [← Ty.same_eq _ _ h]
    exact infer_sound f.body k
  · cases h

end Verum
