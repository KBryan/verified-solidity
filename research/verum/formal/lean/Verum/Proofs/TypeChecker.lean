import Verum.Core.Infer

/-!
# The type checker accepts just the well-typed expressions

`infer_sound`: what it accepts has the type that it gives. `infer_complete`:
it accepts everything that has a type, and gives that one. So a refusal says
that there is no type, and not that the checker is too weak to find it.

The second needs `Expr.armed`: each `match` has an arm. A `match` without arms
is exhaustive for a data type without constructors, and then has every type,
of which none can be found. Verum cannot write such a data type.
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

/-! ## Completeness -/

mutual

theorem Ty.same_self : (τ : Ty) → τ.same τ = true
  | .uint | .bool | .unit => rfl
  | .record r | .data r => by simpa [Ty.same] using Ty.sameAll_self r

theorem Ty.sameAll_self : (r : Ctx) → Ty.sameAll r r = true
  | [] => rfl
  | (x, τ) :: r => by simp [Ty.sameAll, Ty.same_self τ, Ty.sameAll_self r]

end

mutual

/-- **The type checker finds every type.** -/
theorem infer_complete : (e : Expr) → {Γ : Ctx} → {τ : Ty} → HasTy Γ e τ → e.armed = true →
    e.infer Γ = some τ
  | .uint _, _, _, .uint _, _ | .bool _, _, _, .bool _, _ | .unit, _, _, .unit, _ => rfl
  | .var _, _, _, .var h, _ => h
  | .arith _ a b, _, _, .arith ha hb, h | .cmp _ a b, _, _, .cmp ha hb, h
  | .and a b, _, _, .and ha hb, h | .or a b, _, _, .or ha hb, h => by
    simp only [Expr.armed, Bool.and_eq_true] at h
    simp only [Expr.infer, infer_complete a ha h.1, infer_complete b hb h.2]
  | .eq a b, _, _, .eq (τ := τ) base ha hb, h => by
    simp only [Expr.armed, Bool.and_eq_true] at h
    have ha := infer_complete a ha h.1
    have hb := infer_complete b hb h.2
    cases τ <;> first | (cases base; done) | simp only [Expr.infer, ha, hb]
  | .not a, _, _, .not ha, h => by
    simp only [Expr.infer, infer_complete a ha (by simpa [Expr.armed] using h)]
  | .ite c t e, _, _, .ite hc ht he, h => by
    simp only [Expr.armed, Bool.and_eq_true] at h
    simp only [Expr.infer, infer_complete c hc h.1, infer_complete t ht h.2.1,
      infer_complete e he h.2.2, Ty.same_self, ite_true]
  | .letE x e b, _, _, .letE hx he hb, h => by
    simp only [Expr.armed, Bool.and_eq_true] at h
    simp only [Expr.infer, hx, infer_complete e he h.1, infer_complete b hb h.2]
  | .assertE c b, _, _, .assertE hc hb, h | .checkE c b, _, _, .checkE hc hb, h => by
    simp only [Expr.armed, Bool.and_eq_true] at h
    simp only [Expr.infer, infer_complete c hc h.1, infer_complete b hb h.2]
  | .call args b, _, _, .call ha hn hb, h => by
    simp only [Expr.armed, Bool.and_eq_true] at h
    simp only [Expr.infer, inferFields_complete args ha h.1, infer_complete b hb h.2, ite_eq_left hn]
  | .record fs, _, _, .record hf hn, h => by
    simp only [Expr.infer, inferFields_complete fs hf (by simpa [Expr.armed] using h), ite_eq_left hn]
  | .proj e f, _, _, .proj he hf, h => by
    simp only [Expr.infer, infer_complete e he (by simpa [Expr.armed] using h), hf]
  | .ctor cs c e, _, _, .ctor hc he, h => by
    simp only [Expr.infer, hc, infer_complete e he (by simpa [Expr.armed] using h), Ty.same_self,
      ite_true]
  | .matchE _ .nil, _, _, _, h => by simp [Expr.armed] at h
  | .matchE e (.cons p g b rest), _, _, .matchE he hc ha, h => by
    simp only [Expr.armed, Bool.and_eq_true] at h
    simp only [Expr.infer, infer_complete e he h.1, hc, ite_true]
    exact inferArms_complete _ ha h.2 (by simp)

theorem inferFields_complete : (fs : Fields) → {Γ r : Ctx} → HasTys Γ fs r → fs.armed = true →
    fs.infer Γ = some r
  | .nil, _, _, .nil, _ => rfl
  | .cons _ e fs, _, _, .cons he hf, h => by
    simp only [Fields.armed, Bool.and_eq_true] at h
    simp only [Fields.infer, infer_complete e he h.1, inferFields_complete fs hf h.2]

theorem inferArms_complete : (arms : Arms) → {Γ : Ctx} → {τ σ : Ty} → HasArms Γ τ arms σ →
    arms.armed = true → arms ≠ .nil → arms.infer Γ τ = some σ
  | .nil, _, _, _, _, _, h => absurd rfl h
  | .cons _ g b .nil, _, _, _, .cons hp hf hg hb _, h, _ => by
    simp only [Arms.armed, Bool.and_eq_true] at h
    simp only [Arms.infer, hp, ite_eq_left hf, infer_complete g hg h.1, infer_complete b hb h.2.1]
  | .cons _ g b (.cons q g' b' rest), _, _, _, .cons hp hf hg hb hr, h, _ => by
    simp only [Arms.armed, Bool.and_eq_true] at h
    have hr := inferArms_complete (.cons q g' b' rest) hr
      (by simp only [Arms.armed, Bool.and_eq_true]; exact h.2.2) (by simp)
    rw [Arms.infer]
    simp only [hp, ite_eq_left hf, infer_complete g hg h.1, infer_complete b hb h.2.1, hr,
      Ty.same_self, ite_true]

end

/-- The type checker decides the typing judgement. -/
theorem infer_iff {Γ : Ctx} {e : Expr} {τ : Ty} (h : e.armed = true) :
    e.infer Γ = some τ ↔ HasTy Γ e τ :=
  ⟨infer_sound e, fun t => infer_complete e t h⟩

/-- An expression has at most one type. -/
theorem type_unique {Γ : Ctx} {e : Expr} {τ σ : Ty} (h : e.armed = true) (ht : HasTy Γ e τ)
    (hs : HasTy Γ e σ) : τ = σ := by
  have := (infer_complete e ht h).symm.trans (infer_complete e hs h)
  exact Option.some.inj this

theorem Fn.check_iff {f : Fn} (h : f.body.armed = true) : f.check = true ↔ f.WellTyped := by
  refine ⟨Fn.check_sound, fun ⟨hn, ht⟩ => ?_⟩
  simp only [Fn.check, infer_complete f.body ht h, Ty.same_self, Bool.and_true, decide_eq_true hn]

/-- The hypothesis is needed: this has the type `UInt`, and also `Bool`. -/
theorem armed_needed : ∃ Γ e, HasTy Γ e .uint ∧ HasTy Γ e .bool ∧ e.infer Γ = none :=
  ⟨[("x", .data [])], .matchE (.var "x") .nil,
    .matchE (.var rfl) rfl .nil, .matchE (.var rfl) rfl .nil, rfl⟩

end Verum
