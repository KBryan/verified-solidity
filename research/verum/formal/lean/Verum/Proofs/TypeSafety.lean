import Verum.Proofs.Correspondence

/-!
# Well-typed expressions do not get stuck, and keep their type
-/

namespace Verum

/-! ## Environments -/

theorem HasVs.lookup {ρ : Env} {Γ : Ctx} {x : Name} {τ : Ty} :
    HasVs ρ Γ → Γ.lookup x = some τ → ∃ v, ρ.lookup x = some v ∧ HasV v τ
  | .cons (x := y) hv hs, h => by
    by_cases e : x = y
    · subst e
      simp only [List.lookup_cons_self, Option.some.injEq] at h ⊢
      subst h
      exact ⟨_, rfl, hv⟩
    · have e := beq_eq_false_iff_ne.mpr e
      simp only [List.lookup, e] at h ⊢
      exact hs.lookup h

/-- A context without a name means an environment without it. -/
theorem HasVs.lookup_none {ρ : Env} {Γ : Ctx} {x : Name} :
    HasVs ρ Γ → Γ.lookup x = none → ρ.lookup x = none
  | .nil, _ => rfl
  | .cons (x := y) _ hs, h => by
    by_cases e : x = y
    · subst e; simp at h
    · have e := beq_eq_false_iff_ne.mpr e
      simp only [List.lookup, e] at h ⊢
      exact hs.lookup_none h

theorem HasVs.append {ρ δ : Env} {Γ Δ : Ctx} : HasVs δ Δ → HasVs ρ Γ → HasVs (δ ++ ρ) (Δ ++ Γ)
  | .nil, h => h
  | .cons hv hs, h => .cons hv (hs.append h)

/-- **Immutability**: under a fresh binding, every older name keeps its value. -/
theorem fresh_binding_preserves {ρ : Env} {Γ : Ctx} {x y : Name} {v w : Value}
    (hρ : Conforms ρ Γ) (fresh : Γ.lookup x = none) (h : ρ.lookup y = some w) :
    List.lookup y ((x, v) :: ρ) = some w := by
  have ne : y ≠ x := by
    intro e; subst e
    rw [hρ.lookup_none fresh] at h
    cases h
  simp [List.lookup, beq_eq_false_iff_ne.mpr ne, h]

/-! ## Patterns -/

mutual

/-- **A pattern binds values of the types that it declares.** -/
theorem Pat.matches_typed : (p : Pat) → {v : Value} → {τ : Ty} → {Δ : Ctx} → {δ : Env} →
    p.types τ = some Δ → HasV v τ → p.matches v = some δ → HasVs δ Δ
  | .wild, _, _, _, _, ht, _, hm => by
    simp only [Pat.types, Pat.matches, Option.some.injEq] at ht hm
    subst ht hm; exact .nil
  | .bind x, _, _, _, _, ht, hv, hm => by
    simp only [Pat.types, Pat.matches, Option.some.injEq] at ht hm
    subst ht hm; exact .cons hv .nil
  | .uint n, _, _, _, _, ht, hv, hm => by
    cases hv <;> simp only [Pat.types, reduceCtorEq, Option.some.injEq] at ht
    simp only [Pat.matches, Option.ite_none_right_eq_some, Option.some.injEq] at hm
    rw [← ht, ← hm.2]; exact .nil
  | .bool b, _, _, _, _, ht, hv, hm => by
    cases hv <;> simp only [Pat.types, reduceCtorEq, Option.some.injEq] at ht
    simp only [Pat.matches, Option.ite_none_right_eq_some, Option.some.injEq] at hm
    rw [← ht, ← hm.2]; exact .nil
  | .ctor c p, _, _, _, _, ht, hv, hm => by
    cases hv <;> simp only [Pat.types, reduceCtorEq] at ht
    rename_i hl hv
    simp only [Pat.matches, Option.ite_none_right_eq_some] at hm
    obtain ⟨e, hm⟩ := hm
    subst e
    rw [hl] at ht
    exact p.matches_typed ht hv hm
  | .record ps, _, _, _, _, ht, hv, hm => by
    cases hv <;> simp only [Pat.types, reduceCtorEq] at ht
    rename_i hs
    simp only [Pat.matches] at hm
    exact Pat.matchesAll_typed ps ht hs hm

theorem Pat.matchesAll_typed : (ps : List (Name × Pat)) → {vs : Env} → {r Δ : Ctx} → {δ : Env} →
    Pat.typesAll ps r = some Δ → HasVs vs r → Pat.matchesAll ps vs = some δ → HasVs δ Δ
  | [], _, _, _, _, ht, _, hm => by
    simp only [Pat.typesAll, Pat.matchesAll, Option.some.injEq] at ht hm
    subst ht hm; exact .nil
  | (f, p) :: ps, _, _, _, _, ht, hs, hm => by
    simp only [Pat.typesAll] at ht
    split at ht
    · cases ht
    rename_i τ hf
    obtain ⟨v, hv, hτ⟩ := hs.lookup hf
    split at ht
    · cases ht
    rename_i Δ₁ h₁
    split at ht
    · cases ht
    rename_i Δ₂ h₂
    simp only [Pat.matchesAll, hv] at hm
    split at hm
    · cases hm
    rename_i δ₁ m₁
    split at hm
    · cases hm
    rename_i δ₂ m₂
    cases ht; cases hm
    exact (p.matches_typed h₁ hτ m₁).append (Pat.matchesAll_typed ps h₂ hs m₂)

end

mutual

theorem Pat.total_matches : (p : Pat) → {v : Value} → {τ : Ty} → {Δ : Ctx} →
    p.total = true → p.types τ = some Δ → HasV v τ → ∃ δ, p.matches v = some δ
  | .wild, _, _, _, _, _, _ => ⟨_, rfl⟩
  | .bind _, _, _, _, _, _, _ => ⟨_, rfl⟩
  | .record ps, _, _, _, h, ht, hv => by
    cases hv <;> simp only [Pat.types, reduceCtorEq] at ht
    rename_i hs
    simp only [Pat.matches]
    exact Pat.totalAll_matches ps h ht hs
  | .uint _, _, _, _, h, _, _ | .bool _, _, _, _, h, _, _ | .ctor _ _, _, _, _, h, _, _ => by
    simp [Pat.total] at h

theorem Pat.totalAll_matches : (ps : List (Name × Pat)) → {vs : Env} → {r Δ : Ctx} →
    Pat.totalAll ps = true → Pat.typesAll ps r = some Δ → HasVs vs r →
    ∃ δ, Pat.matchesAll ps vs = some δ
  | [], _, _, _, _, _, _ => ⟨_, rfl⟩
  | (f, p) :: ps, _, _, _, h, ht, hs => by
    simp only [Pat.totalAll, Bool.and_eq_true] at h
    simp only [Pat.typesAll] at ht
    split at ht
    · cases ht
    rename_i τ hf
    obtain ⟨v, hv, hτ⟩ := hs.lookup hf
    split at ht
    · cases ht
    rename_i Δ₁ h₁
    split at ht
    · cases ht
    rename_i Δ₂ h₂
    obtain ⟨δ₁, m₁⟩ := p.total_matches h.1 h₁ hτ
    obtain ⟨δ₂, m₂⟩ := Pat.totalAll_matches ps h.2 h₂ hs
    exact ⟨δ₁ ++ δ₂, by simp [Pat.matchesAll, hv, m₁, m₂]⟩

end

/-! ## Coverage -/

/-- Some arm without a guard matches `v`. -/
def Arms.selects (v : Value) (arms : Arms) : Prop :=
  arms.any (fun p => (p.matches v).isSome) = true

theorem Arms.any_mono {q q' : Pat → Bool} {Γ : Ctx} {τ σ : Ty} :
    {arms : Arms} → HasArms Γ τ arms σ →
    (∀ p Δ, p.types τ = some Δ → q p = true → q' p = true) →
    arms.any q = true → arms.any q' = true
  | .nil, _, _, h => by simp [Arms.any] at h
  | .cons p g b rest, .cons ht _ _ _ hr, k, h => by
    unfold Arms.any at h ⊢
    split at h
    · cases h
    · rename_i heq
      cases heq
      simp only [Bool.or_eq_true] at h ⊢
      exact h.imp (k _ _ ht) (Arms.any_mono hr k)
    · rename_i hne heq
      cases heq
      exact Arms.any_mono hr k h

/-- **A match that passes the coverage test has an arm for every value.** -/
theorem cover_selects {Γ : Ctx} {τ σ : Ty} {arms : Arms} {v : Value}
    (hc : arms.cover τ = true) (ha : HasArms Γ τ arms σ) (hv : HasV v τ) : arms.selects v := by
  simp only [Arms.cover, Bool.or_eq_true] at hc
  rcases hc with hc | hc
  · refine Arms.any_mono ha (fun p Δ ht h => ?_) hc
    obtain ⟨δ, m⟩ := p.total_matches h ht hv
    simp [m]
  · cases hv with
    | data hl hp =>
      rename_i c w cs τ
      simp only [List.all_eq_true] at hc
      have mem : (c, τ) ∈ cs := by
        clear hc ha
        induction cs with
        | nil => simp at hl
        | cons a cs ih =>
          obtain ⟨d, τ'⟩ := a
          simp only [List.lookup] at hl
          split at hl
          · rename_i e
            cases hl
            rw [eq_of_beq e]; exact List.mem_cons_self
          · exact List.mem_cons_of_mem _ (ih hl)
      refine Arms.any_mono ha (fun p Δ ht h => ?_) (hc _ mem)
      cases p <;> simp only [Pat.totalFor, Bool.false_eq_true, Bool.and_eq_true] at h
      rename_i c' p
      have e := eq_of_beq h.1
      subst e
      simp only [Pat.types, hl] at ht
      obtain ⟨δ, m⟩ := p.total_matches h.2 ht hp
      simp [Pat.matches, m]
    | bool b =>
      simp only [Bool.and_eq_true] at hc
      cases b
      · refine Arms.any_mono ha (fun p Δ _ h => ?_) hc.2
        split at h
        · simp [Pat.matches]
        · cases h
      · refine Arms.any_mono ha (fun p Δ _ h => ?_) hc.1
        split at h
        · simp [Pat.matches]
        · cases h
    | _ => simp at hc

/-! ## Type soundness -/

/-- A value of the type, or a classified failure. Never stuck. -/
def Good {α : Type} (P : α → Prop) : Except Stop α → Prop
  | .ok v => P v
  | .error (.fail _) => True
  | .error .stuck => False

theorem Good.stop {α β : Type} {P : α → Prop} {Q : β → Prop} {s : Stop}
    (h : Good P (.error s)) : Good Q (.error s) := by
  cases s with
  | fail _ => trivial
  | stuck => exact h

mutual

theorem eval_good {Γ : Ctx} {ρ : Env} (hρ : Conforms ρ Γ) :
    (e : Expr) → {τ : Ty} → HasTy Γ e τ → Good (HasV · τ) (eval ρ e)
  | .uint _, _, .uint _ => .uint _
  | .bool _, _, .bool _ => .bool _
  | .unit, _, .unit => .unit
  | .var x, _, .var h => by
    obtain ⟨v, hv, ht⟩ := hρ.lookup h
    simp only [eval, hv]; exact ht
  | .arith op a b, _, .arith ha hb => by
    have ha := eval_good hρ a ha
    have hb := eval_good hρ b hb
    unfold eval
    generalize eval ρ a = x at ha
    generalize eval ρ b = y at hb
    cases x with
    | error s => exact ha.stop
    | ok x =>
      cases ha
      cases y with
      | error s => exact hb.stop
      | ok y =>
        cases hb
        simp only
        split
        · exact .uint _
        · trivial
  | .cmp op a b, _, .cmp ha hb => by
    have ha := eval_good hρ a ha
    have hb := eval_good hρ b hb
    unfold eval
    generalize eval ρ a = x at ha
    generalize eval ρ b = y at hb
    cases x with
    | error s => exact ha.stop
    | ok x =>
      cases ha
      cases y with
      | error s => exact hb.stop
      | ok y => cases hb; exact .bool _
  | .eq a b, _, .eq (τ := τ) hτ ha hb => by
    have ha := eval_good hρ a ha
    have hb := eval_good hρ b hb
    unfold eval
    generalize eval ρ a = x at ha
    generalize eval ρ b = y at hb
    cases x with
    | error s => exact ha.stop
    | ok x =>
      cases y with
      | error s => exact hb.stop
      | ok y =>
        cases τ <;> simp only [Ty.isBase, Bool.false_eq_true] at hτ
        · cases ha; cases hb; exact .bool _
        · cases ha; cases hb; exact .bool _
  | .not a, _, .not ha => by
    have ha := eval_good hρ a ha
    unfold eval
    generalize eval ρ a = x at ha
    cases x with
    | error s => exact ha.stop
    | ok x => cases ha; exact .bool _
  | .and a b, _, .and ha hb | .or a b, _, .or ha hb => by
    have ha := eval_good hρ a ha
    have hb := eval_good hρ b hb
    unfold eval
    generalize eval ρ a = x at ha
    generalize eval ρ b = y at hb
    cases x with
    | error s => exact ha.stop
    | ok x =>
      cases ha with
      | bool x =>
        cases y with
        | error s => cases x <;> first | exact .bool _ | exact hb.stop
        | ok y => cases hb; cases x <;> exact .bool _
  | .ite c t e, _, .ite hc ht he => by
    have hc := eval_good hρ c hc
    have ht := eval_good hρ t ht
    have he := eval_good hρ e he
    unfold eval
    generalize eval ρ c = x at hc
    cases x with
    | error s => exact hc.stop
    | ok x =>
      cases hc with
      | bool x => cases x <;> assumption
  | .letE x e b, _, .letE _ he hb => by
    have he := eval_good hρ e he
    unfold eval
    generalize eval ρ e = x at he
    cases x with
    | error s => exact he.stop
    | ok x => exact eval_good (.cons he hρ) b hb
  | .assertE c b, _, .assertE hc hb | .checkE c b, _, .checkE hc hb => by
    have hc := eval_good hρ c hc
    have hb := eval_good hρ b hb
    unfold eval
    generalize eval ρ c = x at hc
    cases x with
    | error s => exact hc.stop
    | ok x =>
      cases hc with
      | bool x => cases x <;> first | trivial | assumption
  | .call args b, _, .call ha _ hb => by
    have ha := evalFields_good hρ args ha
    unfold eval
    generalize evalFields ρ args = x at ha
    cases x with
    | error s => exact ha.stop
    | ok vs => exact eval_good ha b hb
  | .record fs, _, .record h _ => by
    have h := evalFields_good hρ fs h
    unfold eval
    generalize evalFields ρ fs = x at h
    cases x with
    | error s => exact h.stop
    | ok vs => exact .record h
  | .proj e f, _, .proj he hf => by
    have he := eval_good hρ e he
    unfold eval
    generalize eval ρ e = x at he
    cases x with
    | error s => exact he.stop
    | ok x =>
      cases he with
      | record hs =>
        obtain ⟨v, hv, ht⟩ := hs.lookup hf
        simp only [hv]; exact ht
  | .ctor cs c e, _, .ctor hc he => by
    have he := eval_good hρ e he
    unfold eval
    generalize eval ρ e = x at he
    cases x with
    | error s => exact he.stop
    | ok x => exact .data hc he
  | .matchE e arms, _, .matchE he hc ha => by
    have he := eval_good hρ e he
    unfold eval
    generalize eval ρ e = x at he
    cases x with
    | error s => exact he.stop
    | ok v => exact evalArms_good hρ he arms ha (cover_selects hc ha he)

theorem evalFields_good {Γ : Ctx} {ρ : Env} (hρ : Conforms ρ Γ) :
    (fs : Fields) → {r : Ctx} → HasTys Γ fs r → Good (HasVs · r) (evalFields ρ fs)
  | .nil, _, .nil => .nil
  | .cons x e fs, _, .cons he hs => by
    have he := eval_good hρ e he
    have hs := evalFields_good hρ fs hs
    unfold evalFields
    generalize eval ρ e = a at he
    generalize evalFields ρ fs = b at hs
    cases a with
    | error s => exact he.stop
    | ok v =>
      cases b with
      | error s => exact hs.stop
      | ok vs => exact .cons he hs

theorem evalArms_good {Γ : Ctx} {ρ : Env} (hρ : Conforms ρ Γ) {v : Value} {τ : Ty} (hv : HasV v τ) :
    (arms : Arms) → {σ : Ty} → HasArms Γ τ arms σ → arms.selects v →
    Good (HasV · σ) (evalArms ρ v arms)
  | .nil, _, _, h => by simp [Arms.selects, Arms.any] at h
  | .cons p g b rest, _, .cons ht _ hg hb hr, h => by
    -- If this arm is not taken, a later one is.
    have later : (g = .bool true → p.matches v = none) → rest.selects v := by
      intro no
      unfold Arms.selects Arms.any at h
      split at h
      · cases h
      · rename_i heq; cases heq; simpa [no rfl, Arms.selects] using h
      · rename_i heq; cases heq; exact h
    unfold evalArms
    split
    · rename_i hm
      exact evalArms_good hρ hv rest hr (later fun _ => hm)
    · rename_i δ hm
      have hρ' := (p.matches_typed ht hv hm).append hρ
      have hg' := eval_good hρ' g hg
      have hb := eval_good hρ' b hb
      split
      · rename_i s e; rw [e] at hg'; exact hg'.stop
      · exact hb
      · rename_i e
        refine evalArms_good hρ hv rest hr (later fun k => ?_)
        subst k; simp [eval] at e
      · rename_i w h₁ h₂ e
        rw [e] at hg'
        cases hg' with
        | bool x => cases x <;> contradiction

end

/-- **Preservation**: the value of an expression has its type. -/
theorem type_preservation {Γ : Ctx} {ρ : Env} {e : Expr} {τ : Ty} {v : Value}
    (ht : HasTy Γ e τ) (hρ : Conforms ρ Γ) (h : Eval ρ e (.ok v)) : HasV v τ := by
  have := eval_good hρ e ht
  rwa [eval_complete h] at this

/-- **Progress**: a well-typed expression has a value of its type, or a
classified failure. It is never stuck. -/
theorem progress {Γ : Ctx} {ρ : Env} {e : Expr} {τ : Ty}
    (ht : HasTy Γ e τ) (hρ : Conforms ρ Γ) :
    (∃ v, Eval ρ e (.ok v) ∧ HasV v τ) ∨ ∃ f, Eval ρ e (.error f) := by
  have := eval_good hρ e ht
  match h : eval ρ e with
  | .ok v => rw [h] at this; exact .inl ⟨v, eval_sound h, this⟩
  | .error (.fail f) => exact .inr ⟨f, eval_sound h⟩
  | .error .stuck => rw [h] at this; exact this.elim

/-- Progress of closed expressions. -/
theorem progress_closed {e : Expr} {τ : Ty} (ht : HasTy [] e τ) :
    (∃ v, Eval [] e (.ok v) ∧ HasV v τ) ∨ ∃ f, Eval [] e (.error f) := progress ht .nil

/-- **A covered match chooses an arm**: it has a value or a classified failure
of a guard or a body, and never ends without an arm. -/
theorem match_progress {Γ : Ctx} {ρ : Env} {τ σ : Ty} {arms : Arms} {v : Value}
    (hρ : Conforms ρ Γ) (hv : HasV v τ) (ha : HasArms Γ τ arms σ) (hc : arms.cover τ = true) :
    ∃ r, EvalArms ρ v arms r := by
  have g := evalArms_good hρ hv arms ha (cover_selects hc ha hv)
  have a := evalArms_agrees ρ v arms
  match h : evalArms ρ v arms with
  | .ok w => rw [h] at a; exact ⟨_, a⟩
  | .error (.fail f) => rw [h] at a; exact ⟨_, a⟩
  | .error .stuck => rw [h] at g; exact g.elim

end Verum
