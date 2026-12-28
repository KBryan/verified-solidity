import Verum.Compiler.Preservation
import Verum.Proofs.TypeChecker

/-!
# What the preservation proof means for whole expressions
-/

namespace Verum

open Target

/-- What the machine must do for a result of the source: leave the word of the
value on the stack that it was given, or revert with the category. -/
def Observes (s : Stack) : Except Failure Value → Except Halt Stack → Prop
  | .ok v, out => ∃ w, Represents v w ∧ out = .ok (w :: s)
  | .error f, out => out = .error (.revert f.code)

theorem Failure.code_injective {f g : Failure} (h : f.code = g.code) : f = g := by
  cases f <;> cases g <;> first | rfl | (exfalso; revert h; decide)

theorem Simulates.observes {m : Mode} {c : Code} {s : Stack} {r : Except Failure Value}
    (h : Simulates m c s s (embed r))
    (ok : ∀ f, r = .error f → m = .erased → f.classify = .refusal) :
    Observes s r (run c s) := by
  cases r with
  | ok v =>
    obtain ⟨w, hr, h⟩ := h
    exact ⟨w, hr, by simpa [run, exec] using h []⟩
  | error f => simpa [run, Observes] using h (ok f rfl) []

/-- **Semantic preservation, guarded.** For every expression that the compiler
supports, every environment and every stack that holds it, the machine does
what the source semantics says: values and all five failures. -/
theorem compile_correct {e : Expr} {Δ : Layout} {ρ : Env} {s : Stack} {c : Code}
    {r : Except Failure Value} (hc : compile .guarded Δ e = some c) (hm : Matches Δ ρ s)
    (he : Eval ρ e r) : Observes s r (run c s) := by
  have := compile_simulates .guarded e hc hm
  rw [eval_complete he] at this
  exact this.observes fun _ _ h => nomatch h

/-- **Semantic preservation, erased.** The same without any test of an
obligation, if none of them fails: `Holds ρ e` is what a verifier has to
establish. -/
theorem compile_erased_correct {e : Expr} {Δ : Layout} {ρ : Env} {s : Stack} {c : Code}
    {r : Except Failure Value} (hc : compile .erased Δ e = some c) (hm : Matches Δ ρ s)
    (ok : Holds ρ e) (he : Eval ρ e r) : Observes s r (run c s) := by
  have := compile_simulates .erased e hc hm
  rw [eval_complete he] at this
  refine this.observes fun f h _ => ok f ?_
  rw [eval_complete he, h]; rfl

/-- The other direction: what the guarded code does tells what the source
means, so nothing that the machine does is without a cause in the source. -/
theorem compile_reflects {e : Expr} {Γ : Ctx} {τ : Ty} {Δ : Layout} {ρ : Env} {s : Stack}
    {c : Code} (hc : compile .guarded Δ e = some c) (hm : Matches Δ ρ s)
    (ht : HasTy Γ e τ) (hρ : Conforms ρ Γ) :
    (∀ s', run c s = .ok s' → ∃ v w, Eval ρ e (.ok v) ∧ Represents v w ∧ s' = w :: s) ∧
    (∀ f : Failure, run c s = .error (.revert f.code) → Eval ρ e (.error f)) ∧
    run c s ≠ .error .underflow := by
  rcases progress ht hρ with ⟨v, he, _⟩ | ⟨f, he⟩
  · obtain ⟨w, hr, h⟩ := compile_correct hc hm he
    rw [h]
    refine ⟨fun s' k => ?_, fun f k => (nomatch k), fun k => (nomatch k)⟩
    cases k; exact ⟨v, w, he, hr, rfl⟩
  · have h : run c s = .error (.revert f.code) := compile_correct hc hm he
    rw [h]
    refine ⟨fun s' k => (nomatch k), fun g k => ?_, fun k => (nomatch k)⟩
    injection k with k
    injection k with k
    rw [← Failure.code_injective k]; exact he

/-- **What a verifier proves of an expression**, for every environment of the
right types. Lean does not know whether Z3 has established it for a program:
that stays an assumption about `reachc`. -/
def Verified (Γ : Ctx) (e : Expr) : Prop := ∀ ρ, Conforms ρ Γ → Holds ρ e

/-- **Erasure is sound for verified expressions.** Under every environment of
the right types, code without tests of obligations does exactly what code with
them does. -/
theorem verified_erasure {e : Expr} {Γ : Ctx} {τ : Ty} {Δ : Layout} {ρ : Env} {s : Stack}
    {c c' : Code} (hv : Verified Γ e) (ht : HasTy Γ e τ) (hρ : Conforms ρ Γ)
    (hc : compile .erased Δ e = some c) (hc' : compile .guarded Δ e = some c')
    (hm : Matches Δ ρ s) : run c s = run c' s := by
  rcases progress ht hρ with ⟨v, he, _⟩ | ⟨f, he⟩
  · obtain ⟨w, hr, h⟩ := compile_erased_correct hc hm (hv ρ hρ) he
    obtain ⟨w', hr', h'⟩ := compile_correct hc' hm he
    have : w = w' := by cases hr <;> cases hr' <;> rfl
    rw [h, h', this]
  · have h : run c s = .error (.revert f.code) := compile_erased_correct hc hm (hv ρ hρ) he
    have h' : run c' s = .error (.revert f.code) := compile_correct hc' hm he
    rw [h, h']

/-- The hypothesis is needed. `0 - 1` fails in the source, and erased code
gives `UInt.max` for it, as the EVM does in an `unchecked` block. -/
theorem erasure_needs_verification :
    ∃ e c, compile .erased [] e = some c ∧ Eval [] e (.error .underflow) ∧
      run c [] = .ok [BitVec.ofNat 256 uintMax] :=
  ⟨.arith .sub (.uint 0) (.uint 1), _, rfl, eval_sound rfl, rfl⟩

/-! ## What the compiler supports -/

/-- Every name of the context has a place in the layout. -/
def Places (Δ : Layout) (Γ : Ctx) : Prop := ∀ x τ, Γ.lookup x = some τ → ∃ i, Δ.slot x = some i

theorem Places.push {Δ : Layout} {Γ : Ctx} (h : Places Δ Γ) : Places (none :: Δ) Γ := by
  intro x τ hx
  obtain ⟨i, hi⟩ := h x τ hx
  exact ⟨i + 1, by simp [Layout.slot, hi]⟩

theorem Places.bind {Δ : Layout} {Γ : Ctx} (h : Places Δ Γ) (x : Name) (τ : Ty) :
    Places (some x :: Δ) ((x, τ) :: Γ) := by
  intro y σ hy
  by_cases e : y = x
  · exact ⟨0, by simp [Layout.slot, e]⟩
  · simp only [List.lookup, beq_eq_false_iff_ne.mpr e] at hy
    obtain ⟨i, hi⟩ := h y σ hy
    exact ⟨i + 1, by simp [Layout.slot, e, hi]⟩

theorem slot_of_mem {Δ : Layout} {x : Name} (h : some x ∈ Δ) : ∃ i, Δ.slot x = some i := by
  induction Δ with
  | nil => cases h
  | cons a Δ ih =>
    cases a with
    | none =>
      obtain ⟨i, hi⟩ := ih (by simpa using h)
      exact ⟨i + 1, by simp [Layout.slot, hi]⟩
    | some y =>
      by_cases e : x = y
      · exact ⟨0, by simp [Layout.slot, e]⟩
      · obtain ⟨i, hi⟩ := ih (by simpa [e] using h)
        exact ⟨i + 1, by simp [Layout.slot, e, hi]⟩

theorem HasTys.keys {Γ r : Ctx} : {fs : Fields} → HasTys Γ fs r → r.map Prod.fst = fs.keys
  | .nil, .nil => rfl
  | .cons _ _ _, .cons _ h => by simp [Fields.keys, h.keys]

theorem lookup_key {Γ : Ctx} {x : Name} {τ : Ty} (h : Γ.lookup x = some τ) :
    x ∈ Γ.map Prod.fst := by
  induction Γ with
  | nil => cases h
  | cons a Γ ih =>
    obtain ⟨y, σ⟩ := a
    by_cases e : x = y
    · simp [e]
    · simp only [List.lookup, beq_eq_false_iff_ne.mpr e] at h
      exact List.mem_cons_of_mem _ (ih h)

mutual

/-- **Every well-typed expression of the supported part is compiled.** -/
theorem compile_total (m : Mode) : (e : Expr) → {Γ : Ctx} → {Δ : Layout} → {τ : Ty} →
    HasTy Γ e τ → e.supported = true → Places Δ Γ → ∃ c, compile m Δ e = some c
  | .uint _, _, _, _, _, _, _ | .bool _, _, _, _, _, _, _ | .unit, _, _, _, _, _, _ => ⟨_, rfl⟩
  | .var x, _, _, _, .var h, _, hp => by
    obtain ⟨i, hi⟩ := hp x _ h
    exact ⟨_, by simp only [compile, hi]; rfl⟩
  | .arith op a b, _, _, _, .arith ha hb, h, hp | .cmp op a b, _, _, _, .cmp ha hb, h, hp
  | .eq a b, _, _, _, .eq _ ha hb, h, hp => by
    simp only [Expr.supported, Bool.and_eq_true] at h
    obtain ⟨ca, ha⟩ := compile_total m a ha h.1 hp
    obtain ⟨cb, hb⟩ := compile_total m b hb h.2 hp.push
    exact ⟨_, by simp only [compile, ha, hb]; rfl⟩
  | .and a b, _, _, _, .and ha hb, h, hp | .or a b, _, _, _, .or ha hb, h, hp
  | .assertE a b, _, _, _, .assertE ha hb, h, hp
  | .checkE a b, _, _, _, .checkE ha hb, h, hp => by
    simp only [Expr.supported, Bool.and_eq_true] at h
    obtain ⟨ca, ha⟩ := compile_total m a ha h.1 hp
    obtain ⟨cb, hb⟩ := compile_total m b hb h.2 hp
    exact ⟨_, by simp only [compile, ha, hb]; rfl⟩
  | .not a, _, _, _, .not ha, h, hp => by
    obtain ⟨ca, ha⟩ := compile_total m a ha h hp
    exact ⟨_, by simp only [compile, ha]; rfl⟩
  | .ite c t e, _, _, _, .ite hc ht he, h, hp => by
    simp only [Expr.supported, Bool.and_eq_true] at h
    obtain ⟨cc, hc⟩ := compile_total m c hc h.1 hp
    obtain ⟨ct, ht⟩ := compile_total m t ht h.2.1 hp
    obtain ⟨ce, he⟩ := compile_total m e he h.2.2 hp
    exact ⟨_, by simp only [compile, hc, ht, he]; rfl⟩
  | .letE x a b, _, _, _, .letE _ ha hb, h, hp => by
    simp only [Expr.supported, Bool.and_eq_true] at h
    obtain ⟨ca, ha⟩ := compile_total m a ha h.1 hp
    obtain ⟨cb, hb⟩ := compile_total m b hb h.2 (hp.bind x _)
    exact ⟨_, by simp only [compile, ha, hb]; rfl⟩
  | .call args b, _, _, _, .call ha hn hb, h, hp => by
    simp only [Expr.supported, Bool.and_eq_true] at h
    have keys := ha.keys
    obtain ⟨ca, ha⟩ := compileArgs_total m args ha h.1 hp
    obtain ⟨cb, hb⟩ := compile_total m b hb h.2 (Δ := args.keys.reverse.map some)
      (fun x τ hx => slot_of_mem (by simpa [← keys] using lookup_key hx))
    rw [keys] at hn
    exact ⟨ca ++ (cb ++ [.slide args.keys.length]), by
      simp only [compile, ha, hb, Option.bind_eq_bind, Option.bind_some, ite_eq_left hn]⟩
  | .record _, _, _, _, _, h, _ | .proj _ _, _, _, _, _, h, _ | .ctor _ _ _, _, _, _, _, h, _
  | .matchE _ _, _, _, _, _, h, _ => by simp [Expr.supported] at h

theorem compileArgs_total (m : Mode) : (fs : Fields) → {Γ r : Ctx} → {Δ : Layout} →
    HasTys Γ fs r → fs.supported = true → Places Δ Γ → ∃ c, compileArgs m Δ fs = some c
  | .nil, _, _, _, _, _, _ => ⟨_, rfl⟩
  | .cons _ e fs, _, _, _, .cons he hs, h, hp => by
    simp only [Fields.supported, Bool.and_eq_true] at h
    obtain ⟨ce, he⟩ := compile_total m e he h.1 hp
    obtain ⟨cs, hs⟩ := compileArgs_total m fs hs h.2 hp.push
    exact ⟨_, by simp only [compileArgs, he, hs]; rfl⟩

end

mutual

theorem Expr.supported_armed : (e : Expr) → e.supported = true → e.armed = true
  | .uint _, _ | .bool _, _ | .unit, _ | .var _, _ => rfl
  | .arith _ a b, h | .cmp _ a b, h | .eq a b, h | .and a b, h | .or a b, h | .letE _ a b, h
  | .assertE a b, h | .checkE a b, h => by
    simp only [Expr.supported, Bool.and_eq_true] at h
    simp only [Expr.armed, a.supported_armed h.1, b.supported_armed h.2, Bool.and_self]
  | .not a, h => by
    simp only [Expr.armed, a.supported_armed (by simpa [Expr.supported] using h)]
  | .ite c t e, h => by
    simp only [Expr.supported, Bool.and_eq_true] at h
    simp only [Expr.armed, c.supported_armed h.1, t.supported_armed h.2.1,
      e.supported_armed h.2.2, Bool.and_self]
  | .call args b, h => by
    simp only [Expr.supported, Bool.and_eq_true] at h
    simp only [Expr.armed, args.supported_armed h.1, b.supported_armed h.2, Bool.and_self]
  | .record _, h | .proj _ _, h | .ctor _ _ _, h | .matchE _ _, h => by
    simp [Expr.supported] at h

theorem Fields.supported_armed : (fs : Fields) → fs.supported = true → fs.armed = true
  | .nil, _ => rfl
  | .cons _ e fs, h => by
    simp only [Fields.supported, Bool.and_eq_true] at h
    simp only [Fields.armed, e.supported_armed h.1, fs.supported_armed h.2, Bool.and_self]

end

/-! ## Functions -/

/-- The parameters of a function on the stack, the last one on top. -/
def Fn.layout (f : Fn) : Layout := (f.params.map Prod.fst).reverse.map some

/-- **What two tests that run establish for all arguments.** If the type
checker accepts a function and the compiler supports it, then for all
arguments of the declared types it has one result, and the guarded code shows
that one. `verum-fixtures` runs both tests on each function that it reads from
the production parser; the recorded cases are only some of the arguments. -/
theorem Fn.check_correct {f : Fn} (hf : f.check = true) (hs : f.body.supported = true) :
    ∃ c, compile .guarded f.layout f.body = some c ∧
      ∀ ρ s, Conforms ρ f.params → Matches f.layout ρ s →
        ∃ r, Eval ρ f.body r ∧ (∀ r', Eval ρ f.body r' → r' = r) ∧ Observes s r (run c s) := by
  have ht := (Fn.check_sound hf).2
  obtain ⟨c, hc⟩ := compile_total .guarded f.body ht hs (Δ := f.layout)
    fun _ _ hx => slot_of_mem (by simpa [Fn.layout] using lookup_key hx)
  refine ⟨c, hc, fun ρ s hρ hm => ?_⟩
  have one : ∀ {r}, Eval ρ f.body r → ∀ r', Eval ρ f.body r' → r' = r :=
    fun h _ h' => eval_deterministic h' h
  rcases progress ht hρ with ⟨v, he, _⟩ | ⟨g, he⟩
  · exact ⟨_, he, one he, compile_correct hc hm he⟩
  · exact ⟨_, he, one he, compile_correct hc hm he⟩

/-! ## Closed expressions -/

/-- **The main theorem, for a closed expression**: it is compiled, and running
the code from an empty stack shows its value or its failure. -/
theorem compile_closed {e : Expr} {τ : Ty} (ht : HasTy [] e τ) (hs : e.supported = true) :
    ∃ c r, compile .guarded [] e = some c ∧ Eval [] e r ∧ Observes [] r (run c []) := by
  obtain ⟨c, hc⟩ := compile_total .guarded e (Δ := []) ht hs (fun _ _ h => nomatch h)
  have hm : Matches [] [] [] := fun _ _ h => nomatch h
  rcases progress_closed ht with ⟨v, he, _⟩ | ⟨f, he⟩
  · exact ⟨c, _, hc, he, compile_correct hc hm he⟩
  · exact ⟨c, _, hc, he, compile_correct hc hm he⟩

end Verum
