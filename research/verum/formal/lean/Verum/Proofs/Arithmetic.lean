import Verum.Core.UInt256

/-!
# Arithmetic: success, failure and agreement with the natural numbers
-/

namespace Verum

/-! ## When each operation succeeds, and with what -/

theorem checkedAdd_ok {x y : Word} (h : x.toNat + y.toNat ≤ uintMax) :
    ∃ z, checkedAdd x y = .ok z ∧ z.toNat = x.toNat + y.toNat := by
  refine ⟨x + y, by simp [checkedAdd, h], ?_⟩
  rw [BitVec.toNat_add]
  unfold uintMax at h
  omega

theorem checkedSub_ok {x y : Word} (h : y.toNat ≤ x.toNat) :
    ∃ z, checkedSub x y = .ok z ∧ z.toNat + y.toNat = x.toNat := by
  refine ⟨x - y, by simp [checkedSub, h], ?_⟩
  rw [BitVec.toNat_sub_of_le (BitVec.le_def.mpr h)]
  omega

theorem checkedMul_ok {x y : Word} (h : x.toNat * y.toNat ≤ uintMax) :
    ∃ z, checkedMul x y = .ok z ∧ z.toNat = x.toNat * y.toNat := by
  refine ⟨x * y, by simp [checkedMul, h], ?_⟩
  rw [BitVec.toNat_mul]
  apply Nat.mod_eq_of_lt
  unfold uintMax at h
  omega

theorem checkedDiv_ok {x y : Word} (h : y.toNat ≠ 0) :
    ∃ z, checkedDiv x y = .ok z ∧ z.toNat = x.toNat / y.toNat :=
  ⟨x / y, by simp [checkedDiv, h], BitVec.toNat_udiv⟩

theorem checkedMod_ok {x y : Word} (h : y.toNat ≠ 0) :
    ∃ z, checkedMod x y = .ok z ∧ z.toNat = x.toNat % y.toNat :=
  ⟨x % y, by simp [checkedMod, h], BitVec.toNat_umod⟩

/-! ## When each operation fails, and how -/

theorem checkedAdd_error {x y : Word} (h : uintMax < x.toNat + y.toNat) :
    checkedAdd x y = .error .overflow := by
  simp [checkedAdd, Nat.not_le.mpr h]

theorem checkedSub_error {x y : Word} (h : x.toNat < y.toNat) :
    checkedSub x y = .error .underflow := by
  simp [checkedSub, Nat.not_le.mpr h]

theorem checkedMul_error {x y : Word} (h : uintMax < x.toNat * y.toNat) :
    checkedMul x y = .error .overflow := by
  simp [checkedMul, Nat.not_le.mpr h]

theorem checkedDiv_error {x y : Word} (h : y.toNat = 0) : checkedDiv x y = .error .divByZero := by
  simp [checkedDiv, h]

theorem checkedMod_error {x y : Word} (h : y.toNat = 0) : checkedMod x y = .error .divByZero := by
  simp [checkedMod, h]

/-! ## The executable operations meet the specification, and nothing else does -/

theorem arith_sound (op : ArithOp) (x y : Word) : ArithRel op x y (op.eval x y) := by
  cases op
  · by_cases h : x.toNat + y.toNat ≤ uintMax
    · obtain ⟨z, hz, e⟩ := checkedAdd_ok h
      simp only [ArithOp.eval, hz]; exact .add e
    · have h := Nat.not_le.mp h
      simp only [ArithOp.eval, checkedAdd_error h]; exact .addOverflow h
  · by_cases h : y.toNat ≤ x.toNat
    · obtain ⟨z, hz, e⟩ := checkedSub_ok h
      simp only [ArithOp.eval, hz]; exact .sub e
    · have h := Nat.not_le.mp h
      simp only [ArithOp.eval, checkedSub_error h]; exact .subUnderflow h
  · by_cases h : x.toNat * y.toNat ≤ uintMax
    · obtain ⟨z, hz, e⟩ := checkedMul_ok h
      simp only [ArithOp.eval, hz]; exact .mul e
    · have h := Nat.not_le.mp h
      simp only [ArithOp.eval, checkedMul_error h]; exact .mulOverflow h
  · by_cases h : y.toNat = 0
    · simp only [ArithOp.eval, checkedDiv_error h]; exact .divZero h
    · obtain ⟨z, hz, e⟩ := checkedDiv_ok (x := x) h
      simp only [ArithOp.eval, hz]
      refine .div (r := x.toNat % y.toNat) ?_ (Nat.mod_lt _ (Nat.pos_of_ne_zero h))
      rw [e, Nat.div_add_mod]
  · by_cases h : y.toNat = 0
    · simp only [ArithOp.eval, checkedMod_error h]; exact .modZero h
    · obtain ⟨z, hz, e⟩ := checkedMod_ok (x := x) h
      simp only [ArithOp.eval, hz]
      refine .mod (q := x.toNat / y.toNat) ?_ ?_
      · rw [e, Nat.div_add_mod]
      · rw [e]; exact Nat.mod_lt _ (Nat.pos_of_ne_zero h)

private theorem quotient_unique {d q q' r r' : Nat} (h : d * q + r = d * q' + r')
    (hr : r < d) (hr' : r' < d) : q = q' ∧ r = r' := by
  have e : ∀ {q r : Nat}, r < d → (d * q + r) / d = q := by
    intro q r h
    rw [Nat.mul_add_div (by omega), Nat.div_eq_of_lt h, Nat.add_zero]
  have hq : q = q' := by rw [← e hr (q := q), h, e hr']
  subst hq
  exact ⟨rfl, by omega⟩

/-- The specification allows one result. -/
theorem arith_unique {op : ArithOp} {x y : Word} {r s : Except Failure Word}
    (h : ArithRel op x y r) (k : ArithRel op x y s) : r = s := by
  cases h with
  | div e l =>
    cases k with
    | div e' l' => rw [BitVec.eq_of_toNat_eq (quotient_unique (e.symm.trans e') l l').1]
    | divZero => omega
  | mod e l =>
    cases k with
    | mod e' l' => rw [BitVec.eq_of_toNat_eq (quotient_unique (e.symm.trans e') l l').2]
    | modZero => omega
  | _ =>
    cases k <;> first
      | rfl
      | (exfalso; have := Word.le_max ‹_›; omega)
      | (congr 1; apply BitVec.eq_of_toNat_eq; omega)

theorem arith_iff {op : ArithOp} {x y : Word} {r : Except Failure Word} :
    ArithRel op x y r ↔ op.eval x y = r :=
  ⟨fun h => arith_unique (arith_sound op x y) h, fun h => h ▸ arith_sound op x y⟩

/-- An operator never fails as a run-time refusal: each failure is something
that the verifier must exclude. -/
theorem arith_failure_is_obligation {op : ArithOp} {x y : Word} {f : Failure}
    (h : op.eval x y = .error f) : f.classify = .obligation := by
  have := arith_iff.mpr h
  cases this <;> rfl

/-- The result of a successful operation is in range, and so is its value as a
natural number: nothing wrapped. -/
theorem arith_in_range {op : ArithOp} {x y z : Word} (_ : op.eval x y = .ok z) :
    z.toNat ≤ uintMax := z.le_max

end Verum
