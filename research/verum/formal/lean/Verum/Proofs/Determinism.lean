import Verum.Proofs.Correspondence

/-!
# Determinism, bindings, conditionals and claims
-/

namespace Verum

/-- **Determinism**, failures included. -/
theorem eval_deterministic {ρ : Env} {e : Expr} {r₁ r₂ : Except Failure Value}
    (h₁ : Eval ρ e r₁) (h₂ : Eval ρ e r₂) : r₁ = r₂ :=
  embed_injective ((eval_complete h₁).symm.trans (eval_complete h₂))

/-- One arm at most is chosen, so a match has one result. -/
theorem evalArms_deterministic {ρ : Env} {v : Value} {arms : Arms} {r₁ r₂ : Except Failure Value}
    (h₁ : EvalArms ρ v arms r₁) (h₂ : EvalArms ρ v arms r₂) : r₁ = r₂ :=
  embed_injective ((evalArms_complete h₁).symm.trans (evalArms_complete h₂))

/-! ## Bindings are immutable

Nothing changes an environment. What there is to prove is that a binding is
seen by what follows it, and that a new one leaves the others as they were. -/

theorem lookup_bound (ρ : Env) (x : Name) (v : Value) :
    List.lookup x ((x, v) :: ρ) = some v := by simp

theorem lookup_other {ρ : Env} {x y : Name} {v : Value} (h : y ≠ x) :
    List.lookup y ((x, v) :: ρ) = List.lookup y ρ := by
  simp [List.lookup, beq_eq_false_iff_ne.mpr h]

mutual

/-- The names that occur, bound or not. -/
def Expr.names : Expr → List Name
  | .uint _ | .bool _ | .unit => []
  | .var x => [x]
  | .arith _ a b | .cmp _ a b | .eq a b | .and a b | .or a b
  | .assertE a b | .checkE a b => a.names ++ b.names
  | .not a | .proj a _ | .ctor _ _ a => a.names
  | .ite c t e => c.names ++ (t.names ++ e.names)
  | .letE x e b => x :: (e.names ++ b.names)
  -- The body of a call sees only its arguments
  | .call args _ => args.names
  | .record fs => fs.names
  | .matchE e arms => e.names ++ arms.names

def Fields.names : Fields → List Name
  | .nil => []
  | .cons _ e fs => e.names ++ fs.names

def Arms.names : Arms → List Name
  | .nil => []
  | .cons _ g b rest => g.names ++ (b.names ++ rest.names)

end

/-- Two environments that agree on the names in `xs`. -/
def AgreeOn (xs : List Name) (ρ σ : Env) : Prop := ∀ x ∈ xs, ρ.lookup x = σ.lookup x

theorem AgreeOn.left {xs ys : List Name} {ρ σ : Env} (h : AgreeOn (xs ++ ys) ρ σ) :
    AgreeOn xs ρ σ := fun x m => h x (List.mem_append_left _ m)

theorem AgreeOn.right {xs ys : List Name} {ρ σ : Env} (h : AgreeOn (xs ++ ys) ρ σ) :
    AgreeOn ys ρ σ := fun x m => h x (List.mem_append_right _ m)

theorem AgreeOn.append {xs : List Name} {ρ σ : Env} (h : AgreeOn xs ρ σ) (δ : Env) :
    AgreeOn xs (δ ++ ρ) (δ ++ σ) := by
  intro x m
  induction δ with
  | nil => exact h x m
  | cons a δ ih =>
    obtain ⟨y, v⟩ := a
    simp only [List.cons_append, List.lookup]
    split
    · rfl
    · exact ih

mutual

/-- An expression depends only on the names that occur in it. -/
theorem eval_agree {ρ σ : Env} : (e : Expr) → AgreeOn e.names ρ σ → eval ρ e = eval σ e
  | .uint _, _ | .bool _, _ | .unit, _ => rfl
  | .var x, h => by simp only [eval, h x (by simp [Expr.names])]
  | .arith _ a b, h | .cmp _ a b, h | .eq a b, h | .and a b, h | .or a b, h
  | .assertE a b, h | .checkE a b, h => by
    simp only [eval, eval_agree a h.left, eval_agree b h.right]
  | .not a, h | .proj a _, h | .ctor _ _ a, h => by
    simp only [eval, eval_agree a (by simpa [Expr.names] using h)]
  | .ite c t e, h => by
    simp only [eval, eval_agree c h.left, eval_agree t h.right.left, eval_agree e h.right.right]
  | .letE x e b, h => by
    have h' : AgreeOn (e.names ++ b.names) ρ σ := fun y m => h y (List.mem_cons_of_mem _ m)
    simp only [eval, eval_agree e h'.left]
    split
    · rfl
    · rename_i v _
      exact eval_agree b (h'.right.append [(x, v)])
  | .call args b, h => by simp only [eval, evalFields_agree args h]
  | .record fs, h => by simp only [eval, evalFields_agree fs h]
  | .matchE e arms, h => by
    simp only [eval, eval_agree e h.left]
    split
    · rfl
    · exact evalArms_agree _ arms h.right

theorem evalFields_agree {ρ σ : Env} :
    (fs : Fields) → AgreeOn fs.names ρ σ → evalFields ρ fs = evalFields σ fs
  | .nil, _ => rfl
  | .cons _ e fs, h => by
    simp only [evalFields, eval_agree e h.left, evalFields_agree fs h.right]

theorem evalArms_agree {ρ σ : Env} (v : Value) :
    (arms : Arms) → AgreeOn arms.names ρ σ → evalArms ρ v arms = evalArms σ v arms
  | .nil, _ => rfl
  | .cons p g b rest, h => by
    simp only [evalArms, evalArms_agree v rest h.right.right]
    split
    · rfl
    · rename_i δ _
      simp only [eval_agree g (h.left.append δ), eval_agree b (h.right.left.append δ)]

end

/-- **A binding does not disturb what does not mention it.** -/
theorem eval_unused_binding {ρ : Env} {e : Expr} {x : Name} {v : Value} (h : x ∉ e.names) :
    eval ((x, v) :: ρ) e = eval ρ e :=
  eval_agree e fun _ m => lookup_other fun k => h (k ▸ m)

/-- A name that is bound again hides the older one. Verum refuses such a
program: `HasTy.letE` needs a fresh name. -/
theorem eval_shadow {ρ : Env} {e : Expr} {x : Name} {v w : Value} :
    eval ((x, v) :: (x, w) :: ρ) e = eval ((x, v) :: ρ) e := by
  refine eval_agree e fun y _ => ?_
  by_cases h : y = x
  · subst h; simp
  · rw [lookup_other h, lookup_other h, lookup_other h]

/-! ## Only the chosen branch counts -/

theorem ite_true {ρ : Env} {c : Expr} (h : Eval ρ c (.ok (.bool true))) (t e : Expr) :
    eval ρ (.ite c t e) = eval ρ t := by simp [eval, eval_complete h]

theorem ite_false {ρ : Env} {c : Expr} (h : Eval ρ c (.ok (.bool false))) (t e : Expr) :
    eval ρ (.ite c t e) = eval ρ e := by simp [eval, eval_complete h]

/-- **The branch that is not chosen contributes nothing**, whatever it is: it
may fail, or have no meaning. -/
theorem ite_ignores_untaken {ρ : Env} {c : Expr} {b : Bool} (h : Eval ρ c (.ok (.bool b)))
    (t t' e e' : Expr) (ht : b = true → t = t') (he : b = false → e = e') :
    eval ρ (.ite c t e) = eval ρ (.ite c t' e') := by
  cases b
  · rw [ite_false h, ite_false h, he rfl]
  · rw [ite_true h, ite_true h, ht rfl]

/-- `and` and `or` stop early in the same way. -/
theorem and_short_circuit {ρ : Env} {a : Expr} (h : Eval ρ a (.ok (.bool false))) (b : Expr) :
    eval ρ (.and a b) = .ok (.bool false) := by simp [eval, eval_complete h]

theorem or_short_circuit {ρ : Env} {a : Expr} (h : Eval ρ a (.ok (.bool true))) (b : Expr) :
    eval ρ (.or a b) = .ok (.bool true) := by simp [eval, eval_complete h]

/-! ## Claims and tests -/

/-- **No obligation of `e` fails under `ρ`.** This is what the verifier claims
of an expression for every environment that can occur. It is a predicate on
evaluation, and not itself a test that a program makes. -/
def Holds (ρ : Env) (e : Expr) : Prop :=
  ∀ f, eval ρ e = .error (.fail f) → f.classify = .refusal

/-- An `assert` whose claim holds has no effect. -/
theorem assert_erasable {ρ : Env} {c b : Expr} (h : Eval ρ c (.ok (.bool true))) :
    eval ρ (.assertE c b) = eval ρ b := by simp [eval, eval_complete h]

/-- A false `assert` is a failed obligation; a false `check` is a refusal. -/
theorem assert_false {ρ : Env} {c : Expr} (h : Eval ρ c (.ok (.bool false))) (b : Expr) :
    ¬ Holds ρ (.assertE c b) ∧ Eval ρ (.checkE c b) (.error .check) :=
  by
  refine ⟨fun k => ?_, .checkFalse h⟩
  cases k .assertion (by simp [eval, eval_complete h])

end Verum
