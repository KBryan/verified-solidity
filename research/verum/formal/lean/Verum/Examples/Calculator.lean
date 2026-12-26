import Verum.Compiler.Correctness
import Verum.Proofs.TypeChecker

/-!
# `examples/verum/02-calculator`

The functions `min`, `max` and `average`, and the API function `divide`,
written by hand in the syntax of the model. That they are the functions of the
source file is not proved: recorded traces compare them.
-/

namespace Verum.Calculator

def v (x : Name) : Expr := .var x

/-- `fn min(a: UInt, b: UInt) -> UInt = if a < b { a } else { b }` -/
def min : Fn :=
  ⟨[("a", .uint), ("b", .uint)], .uint, .ite (.cmp .lt (v "a") (v "b")) (v "a") (v "b")⟩

/-- `fn max(a: UInt, b: UInt) -> UInt = if a < b { b } else { a }` -/
def max : Fn :=
  ⟨[("a", .uint), ("b", .uint)], .uint, .ite (.cmp .lt (v "a") (v "b")) (v "b") (v "a")⟩

/-- `min(a, b) + (max(a, b) - min(a, b)) / 2` -/
def average : Fn :=
  ⟨[("a", .uint), ("b", .uint)], .uint,
    .arith .add (min.call [v "a", v "b"])
      (.arith .div (.arith .sub (max.call [v "a", v "b"]) (min.call [v "a", v "b"])) (.uint 2))⟩

/-- `(a + b) / 2`, as in `rejected-average.verum`. -/
def badAverage : Fn :=
  ⟨[("a", .uint), ("b", .uint)], .uint,
    .arith .div (.arith .add (v "a") (v "b")) (.uint 2)⟩

/-- `check(b > 0); a / b` -/
def divide : Fn :=
  ⟨[("a", .uint), ("b", .uint)], .uint,
    .checkE (.cmp .gt (v "b") (.uint 0)) (.arith .div (v "a") (v "b"))⟩

theorem average_typed : average.WellTyped := Fn.check_sound (by decide)
theorem divide_typed : divide.WellTyped := Fn.check_sound (by decide)
theorem badAverage_typed : badAverage.WellTyped := Fn.check_sound (by decide)

/-- The arguments, as `a` and `b`. -/
def args (a b : Word) : Env := [("a", .uint a), ("b", .uint b)]

theorem conforms_args {ρ : Env} (h : Conforms ρ average.params) : ∃ a b, ρ = args a b := by
  cases h with
  | cons ha h =>
    cases ha
    cases h with
    | cons hb h => cases hb; cases h; exact ⟨_, _, rfl⟩

private theorem two : (2#256).toNat = 2 := rfl

/-- **`average` is right for all inputs**: it is the mean of the exact sum,
although the sum may be out of range. -/
theorem average_correct (a b : Word) :
    ∃ m : Word, Eval (args a b) average.body (.ok (.uint m)) ∧
      m.toNat = (a.toNat + b.toNat) / 2 := by
  have ha := a.le_max
  have hb := b.le_max
  -- The smaller and the larger one
  have core : ∀ x y : Word, x.toNat ≤ y.toNat →
      ∃ d q m : Word, checkedSub y x = .ok d ∧ checkedDiv d 2#256 = .ok q ∧ checkedAdd x q = .ok m ∧
        m.toNat = (x.toNat + y.toNat) / 2 := by
    intro x y h
    have hy := y.le_max
    obtain ⟨d, hd, ed⟩ := checkedSub_ok h
    obtain ⟨q, hq, eq⟩ := checkedDiv_ok (x := d) (y := 2#256) (by rw [two]; decide)
    rw [two] at eq
    obtain ⟨m, hm, em⟩ := checkedAdd_ok (x := x) (y := q) (by omega)
    exact ⟨d, q, m, hd, hq, hm, by omega⟩
  by_cases h : a.toNat < b.toNat
  · obtain ⟨d, q, m, hd, hq, hm, e⟩ := core a b (by omega)
    refine ⟨m, eval_sound ?_, e⟩
    simp [average, min, max, args, v, Fn.call, eval, evalFields, List.lookup, CmpOp.eval,
      ArithOp.eval, h, hd, hq, hm]
  · obtain ⟨d, q, m, hd, hq, hm, e⟩ := core b a (by omega)
    refine ⟨m, eval_sound ?_, by omega⟩
    simp [average, min, max, args, v, Fn.call, eval, evalFields, List.lookup, CmpOp.eval,
      ArithOp.eval, h, hd, hq, hm]

/-- What `reachc` proves with Z3 for this function, proved here in Lean. -/
theorem average_verified : Verified average.params average.body := by
  intro ρ hρ f h
  obtain ⟨a, b, rfl⟩ := conforms_args hρ
  obtain ⟨m, hm, _⟩ := average_correct a b
  rw [eval_complete hm] at h
  cases h

/-- The simpler formula is not verified: it overflows for two large numbers. -/
theorem badAverage_not_verified : ¬ Verified badAverage.params badAverage.body := by
  intro h
  have hc : Conforms (args (BitVec.ofNat 256 uintMax) 1) badAverage.params :=
    .cons (.uint _) (.cons (.uint _) .nil)
  cases h _ hc .overflow rfl

/-- `divide` can refuse, and nothing else can go wrong. -/
theorem divide_verified : Verified divide.params divide.body := by
  intro ρ hρ f h
  obtain ⟨a, b, rfl⟩ := conforms_args hρ
  by_cases hb : b.toNat = 0
  · simp [divide, args, v, eval, List.lookup, CmpOp.eval, hb] at h
    subst h; rfl
  · have : 0 < b.toNat := by omega
    obtain ⟨z, hz, _⟩ := checkedDiv_ok (x := a) hb
    simp [divide, args, v, eval, List.lookup, CmpOp.eval, ArithOp.eval, this, hz] at h

/-- **From the source to the machine, without a guard.** The erased code of
`average` runs from the two arguments to their mean, for all arguments. -/
theorem average_machine (a b : Word) :
    ∃ c m, compile .erased [some "b", some "a"] average.body = some c ∧
      Target.run c [b, a] = .ok [m, b, a] ∧ m.toNat = (a.toNat + b.toNat) / 2 := by
  obtain ⟨m, hm, e⟩ := average_correct a b
  have hs : Matches [some "b", some "a"] (args a b) [b, a] := by
    intro x u hx
    simp only [args, List.lookup] at hx
    split at hx
    · rename_i h; cases hx; rw [eq_of_beq h]
      exact ⟨1, a, by decide, rfl, .uint a⟩
    · split at hx
      · rename_i h; cases hx; rw [eq_of_beq h]
        exact ⟨0, b, by decide, rfl, .uint b⟩
      · cases hx
  let Δ : Layout := [some "b", some "a"]
  have hc : compile .erased Δ average.body = some ((compile .erased Δ average.body).get rfl) :=
    (Option.some_get _).symm
  obtain ⟨w, hr, h⟩ := compile_erased_correct hc hs (average_verified _ (.cons (.uint a) (.cons (.uint b) .nil))) hm
  cases hr
  exact ⟨_, m, hc, h, e⟩

end Verum.Calculator
