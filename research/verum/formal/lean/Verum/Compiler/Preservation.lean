import Verum.Compiler.Lowering
import Verum.Proofs.TypeSafety
import Verum.Proofs.Determinism

/-!
# The restricted compiler preserves meaning

`compile_correct` covers values and failures in both modes. In the mode
`erased` it says nothing of a run in which an obligation fails: there the code
goes on with a wrapped number, as the Solidity of `reachc` would.
-/

namespace Verum

open Target

/-- The word that stands for a value. -/
inductive Represents : Value → Word → Prop where
  | uint (n : Word) : Represents (.uint n) n
  | bool (b : Bool) : Represents (.bool b) (ofBool b)
  | unit : Represents .unit 0

/-- For values of one type, a word stands for one of them. -/
theorem represents_injective {v v' : Value} {w : Word} {τ : Ty} (h : Represents v w)
    (h' : Represents v' w) (t : HasV v τ) (t' : HasV v' τ) : v = v' := by
  cases h with
  | uint n => cases t; cases t'; cases h'; rfl
  | bool b =>
    cases t
    cases t' with
    | bool b' =>
      generalize e : ofBool b = w at h'
      cases h'
      cases b <;> cases b' <;> first | rfl | simp [ofBool] at e
  | unit => cases t; cases t'; rfl

/-- Comparing words compares values. -/
theorem represents_equal {v u : Value} {x y : Word} {r : Bool} (hx : Represents v x)
    (hy : Represents u y) (h : v.equal u = some r) : decide (y = x) = r := by
  cases hx with
  | uint x =>
    cases hy <;> simp only [Value.equal, Option.some.injEq, reduceCtorEq] at h
    rw [← h]; simp [eq_comm]
  | bool a =>
    cases hy with
    | bool b =>
      simp only [Value.equal, Option.some.injEq] at h
      rw [← h]; cases a <;> cases b <;> rfl
    | _ => cases h
  | unit => cases hy <;> cases h

/-- Every named value is on the stack, where the layout says. -/
def Matches (Δ : Layout) (ρ : Env) (s : Stack) : Prop :=
  ∀ x v, ρ.lookup x = some v → ∃ i w, Δ.slot x = some i ∧ s[i]? = some w ∧ Represents v w

theorem Matches.push {Δ : Layout} {ρ : Env} {s : Stack} (h : Matches Δ ρ s) (w : Word) :
    Matches (none :: Δ) ρ (w :: s) := by
  intro x v hx
  obtain ⟨i, w', hi, hs, hr⟩ := h x v hx
  exact ⟨i + 1, w', by simp [Layout.slot, hi], by simpa using hs, hr⟩

theorem Matches.bind {Δ : Layout} {ρ : Env} {s : Stack} {x : Name} {v : Value} {w : Word}
    (h : Matches Δ ρ s) (hr : Represents v w) :
    Matches (some x :: Δ) ((x, v) :: ρ) (w :: s) := by
  intro y u hy
  by_cases e : y = x
  · subst e
    simp only [List.lookup_cons_self, Option.some.injEq] at hy
    subst hy
    exact ⟨0, w, by simp [Layout.slot], rfl, hr⟩
  · rw [lookup_other e] at hy
    obtain ⟨i, w', hi, hs, hr⟩ := h y u hy
    exact ⟨i + 1, w', by simp [Layout.slot, e, hi], by simpa using hs, hr⟩

/-! ## Arguments of a call -/

inductive RepresentsAll : Env → Stack → Prop where
  | nil : RepresentsAll [] []
  | cons {x : Name} {v : Value} {w : Word} {vs : Env} {ws : Stack} :
      Represents v w → RepresentsAll vs ws → RepresentsAll ((x, v) :: vs) (w :: ws)

theorem RepresentsAll.length {vs : Env} {ws : Stack} :
    RepresentsAll vs ws → ws.length = vs.length
  | .nil => rfl
  | .cons _ h => by simp [h.length]

theorem Matches.args {vs : Env} {ws : Stack} (h : RepresentsAll vs ws) :
    ∀ {Δ : Layout} {ρ : Env} {s : Stack}, Matches Δ ρ s →
      Matches ((vs.map Prod.fst).reverse.map some ++ Δ) (vs.reverse ++ ρ) (ws.reverse ++ s) := by
  induction h with
  | nil => intro Δ ρ s h; simpa using h
  | cons hr _ ih => intro Δ ρ s h; simpa using ih (h.bind hr)

theorem lookup_mem {ρ : Env} {x : Name} {v : Value} (h : ρ.lookup x = some v) : (x, v) ∈ ρ := by
  induction ρ with
  | nil => cases h
  | cons a ρ ih =>
    obtain ⟨y, u⟩ := a
    by_cases e : x = y
    · subst e; simp at h; simp [h]
    · rw [lookup_other e] at h; exact List.mem_cons_of_mem _ (ih h)

theorem lookup_of_mem {ρ : Env} {x : Name} {v : Value} (hn : (ρ.map Prod.fst).Nodup)
    (h : (x, v) ∈ ρ) : ρ.lookup x = some v := by
  induction ρ with
  | nil => cases h
  | cons a ρ ih =>
    obtain ⟨y, u⟩ := a
    simp only [List.map_cons, List.nodup_cons] at hn
    rcases List.mem_cons.mp h with h₁ | h₂
    · cases h₁; simp
    · have : x ≠ y := by
        intro e; subst e
        exact hn.1 (List.mem_map.mpr ⟨(x, v), h₂, rfl⟩)
      rw [lookup_other this]; exact ih hn.2 h₂

theorem Matches.body {vs : Env} {ws : Stack} (h : RepresentsAll vs ws)
    (hn : (vs.map Prod.fst).Nodup) (s : Stack) :
    Matches ((vs.map Prod.fst).reverse.map some) vs (ws.reverse ++ s) := by
  intro x v hx
  have m := Matches.args h (Δ := []) (ρ := []) (s := s) (fun _ _ h => by cases h)
  refine (by simpa using m : Matches _ vs.reverse _) x v (lookup_of_mem ?_ ?_)
  · rw [List.map_reverse]; exact List.pairwise_reverse.mpr (hn.imp Ne.symm)
  · exact List.mem_reverse.mpr (lookup_mem hx)

theorem evalFields_keys {ρ : Env} : (fs : Fields) → {vs : Env} → evalFields ρ fs = .ok vs →
    vs.map Prod.fst = fs.keys
  | .nil, _, h => by cases h; rfl
  | .cons x e fs, _, h => by
    unfold evalFields at h
    split at h
    · cases h
    · split at h
      · cases h
      · cases h; simp [Fields.keys, evalFields_keys fs ‹_›]

/-! ## The machine -/

/-- Skipping exactly some code runs what follows it. -/
theorem exec_skip (c k : Code) (s : Stack) : exec (c ++ k) c.length s = exec k 0 s := by
  induction c with
  | nil => rfl
  | cons i c ih => simpa [exec] using ih

theorem exec_skip_succ (c : Code) (i : Instr) (k : Code) (s : Stack) :
    exec (c ++ i :: k) (c.length + 1) s = exec k 0 s := by
  have := exec_skip (c ++ [i]) k s
  simpa using this

@[simp] theorem ofBool_eq_zero (b : Bool) : (ofBool b = 0#256) = (b = false) := by
  cases b <;> simp [ofBool]

theorem exec_require (f : Failure) (k : Code) (b : Bool) (s : Stack) :
    exec (require f ++ k) 0 (ofBool b :: s) =
      if b then exec k 0 s else .error (.revert f.code) := by
  cases b <;> simp [require, exec, ofBool]

theorem exec_refuse (f : Failure) (k : Code) (b : Bool) (s : Stack) :
    exec (refuse f ++ k) 0 (ofBool b :: s) =
      if b then .error (.revert f.code) else exec k 0 s := by
  cases b <;> simp [refuse, exec, ofBool]

/-! ## The guards of `stdlib_reach.sol` test what they should

Each compares wrapped numbers. These theorems say that the comparison decides
whether the exact result is in range. -/

/-- `x + y >= x`, on words, exactly if the sum is in range. -/
theorem add_guard (x y : Word) : (x + y).toNat < x.toNat ↔ uintMax < x.toNat + y.toNat := by
  have hx := x.isLt
  have hy := y.isLt
  rw [BitVec.toNat_add]
  unfold uintMax
  omega

/-- `x - y <= x`, on words, exactly if `y` is at most `x`. -/
theorem sub_guard (x y : Word) : x.toNat < (x - y).toNat ↔ x.toNat < y.toNat := by
  have hx := x.isLt
  have hy := y.isLt
  rw [BitVec.toNat_sub]
  omega

/-- `(x * y) / y == x`, on words and for `y` other than 0, exactly if the
product is in range. -/
theorem mul_guard (x y : Word) (hy : y ≠ 0) :
    x = (x * y) / y ↔ x.toNat * y.toNat ≤ uintMax := by
  have hy' : 0 < y.toNat := by
    rcases Nat.eq_zero_or_pos y.toNat with h | h
    · exact absurd (BitVec.eq_of_toNat_eq (by simpa using h)) hy
    · exact h
  rw [← BitVec.toNat_inj, BitVec.toNat_udiv, BitVec.toNat_mul]
  constructor
  · intro h
    have h₁ := Nat.div_mul_le_self (x.toNat * y.toNat % 2 ^ 256) y.toNat
    rw [← h] at h₁
    have h₂ := Nat.mod_lt (x.toNat * y.toNat) (show 2 ^ 256 > 0 by decide)
    unfold uintMax
    omega
  · intro h
    rw [Nat.mod_eq_of_lt (by unfold uintMax at h; omega), Nat.mul_div_cancel _ hy']

theorem toNat_eq_zero (y : Word) : y.toNat = 0 ↔ y = 0 := by
  rw [← BitVec.toNat_inj]; simp

/-- **Guarded code** computes the checked operation: the exact result, or a
revert with the category of the failure. -/
theorem exec_arith_guarded (op : ArithOp) (x y : Word) (k : Code) (s : Stack) :
    exec (op.code .guarded ++ k) 0 (y :: x :: s) =
      match op.eval x y with
      | .ok z => exec k 0 (z :: s)
      | .error f => .error (.revert f.code) := by
  cases op
  · have := add_guard x y
    by_cases h : x.toNat + y.toNat ≤ uintMax
    · have n : ¬ (x + y).toNat < x.toNat := by omega
      simp [ArithOp.code, refuse, exec, Instr.binary, ArithOp.eval, checkedAdd, h, n,
        -BitVec.toNat_add]
    · have n : (x + y).toNat < x.toNat := by omega
      simp [ArithOp.code, refuse, exec, Instr.binary, ArithOp.eval, checkedAdd, h, n,
        -BitVec.toNat_add]
  · have := sub_guard x y
    by_cases h : y.toNat ≤ x.toNat
    · have n : ¬ x.toNat < (x - y).toNat := by omega
      simp [ArithOp.code, refuse, exec, Instr.binary, ArithOp.eval, checkedSub, h, n,
        -BitVec.toNat_sub]
    · have n : x.toNat < (x - y).toNat := by omega
      simp [ArithOp.code, refuse, exec, Instr.binary, ArithOp.eval, checkedSub, h, n,
        -BitVec.toNat_sub]
  · by_cases hy : y = 0#256
    · subst hy
      simp [ArithOp.code, require, exec, Instr.binary, ArithOp.eval, checkedMul]
    · have := mul_guard x y hy
      rw [BitVec.mul_comm] at this
      by_cases h : x.toNat * y.toNat ≤ uintMax
      · have n := this.mpr h
        simp [ArithOp.code, require, exec, Instr.binary, ArithOp.eval, checkedMul, h, hy, ← n,
          BitVec.mul_comm x y]
      · have n : ¬ x = y * x / y := fun k => h (this.mp k)
        simp [ArithOp.code, require, exec, Instr.binary, ArithOp.eval, checkedMul, h, hy, n]
  · by_cases hy : y = 0#256
    · simp [ArithOp.code, require, exec, ArithOp.eval, checkedDiv, hy]
    · have := mt (toNat_eq_zero y).mp hy
      simp [ArithOp.code, require, exec, Instr.binary, ArithOp.eval, checkedDiv, hy, this]
  · by_cases hy : y = 0#256
    · simp [ArithOp.code, require, exec, ArithOp.eval, checkedMod, hy]
    · have := mt (toNat_eq_zero y).mp hy
      simp [ArithOp.code, require, exec, Instr.binary, ArithOp.eval, checkedMod, hy, this]

/-- **Erased code** computes the checked operation wherever that succeeds. -/
theorem exec_arith_erased (op : ArithOp) (x y z : Word) (h : op.eval x y = .ok z)
    (k : Code) (s : Stack) :
    exec (op.code .erased ++ k) 0 (y :: x :: s) = exec k 0 (z :: s) := by
  cases op <;>
    simp only [ArithOp.eval, checkedAdd, checkedSub, checkedMul, checkedDiv, checkedMod] at h <;>
    split at h <;> cases h
  · simp [ArithOp.code, exec, Instr.binary, BitVec.add_comm]
  · simp [ArithOp.code, exec, Instr.binary]
  · simp [ArithOp.code, exec, Instr.binary, BitVec.mul_comm]
  · have : ¬ y = 0#256 := mt (toNat_eq_zero y).mpr ‹_›
    simp [ArithOp.code, exec, Instr.binary, this]
  · have : ¬ y = 0#256 := mt (toNat_eq_zero y).mpr ‹_›
    simp [ArithOp.code, exec, Instr.binary, this]

theorem exec_cmp (op : CmpOp) (x y : Word) (k : Code) (s : Stack) :
    exec (op.code ++ k) 0 (y :: x :: s) = exec k 0 (ofBool (op.eval x y) :: s) := by
  cases op <;> simp [CmpOp.code, exec, Instr.binary, CmpOp.eval, ← Nat.not_lt]

/-! ## Simulation -/

/-- Code run on `s₀` does what evaluation says: it leaves the value on `s`, or
reverts with the category of the failure. In the mode `erased` nothing is said
of a failed obligation. Whatever code `k` follows is reached with the value,
or not at all. -/
def Simulates (m : Mode) (c : Code) (s₀ s : Stack) : Except Stop Value → Prop
  | .ok v => ∃ w, Represents v w ∧ ∀ k, exec (c ++ k) 0 s₀ = exec k 0 (w :: s)
  | .error (.fail f) => (m = .erased → f.classify = .refusal) →
      ∀ k, exec (c ++ k) 0 s₀ = .error (.revert f.code)
  | .error .stuck => True

/-- The same for the arguments of a call. -/
def SimulatesAll (m : Mode) (c : Code) (s : Stack) : Except Stop Env → Prop
  | .ok vs => ∃ ws, RepresentsAll vs ws ∧ ∀ k, exec (c ++ k) 0 s = exec k 0 (ws.reverse ++ s)
  | .error (.fail f) => (m = .erased → f.classify = .refusal) →
      ∀ k, exec (c ++ k) 0 s = .error (.revert f.code)
  | .error .stuck => True

/-- Code that first gets to where other code starts. -/
theorem Simulates.after {m : Mode} {c c' : Code} {s₀ s₁ s : Stack} {r : Except Stop Value}
    (h : Simulates m c s₁ s r) (step : ∀ k, exec (c' ++ k) 0 s₀ = exec (c ++ k) 0 s₁) :
    Simulates m c' s₀ s r := by
  match r, h with
  | .ok _, ⟨w, hr, h⟩ => exact ⟨w, hr, fun k => (step k).trans (h k)⟩
  | .error (.fail _), h => exact fun hf k => (step k).trans (h hf k)
  | .error .stuck, _ => trivial

theorem Simulates.seq {m : Mode} {c c' : Code} {s₀ s₁ s : Stack} {r : Except Stop Value}
    (h : Simulates m c s₁ s r) (first : ∀ k, exec (c' ++ k) 0 s₀ = exec k 0 s₁) :
    Simulates m (c' ++ c) s₀ s r :=
  h.after fun k => by rw [List.append_assoc]; exact first _

/-- Code followed by some that keeps the value, and tidies the stack. -/
theorem Simulates.before {m : Mode} {c c' : Code} {s₀ s₁ s : Stack} {r : Except Stop Value}
    (h : Simulates m c s₀ s₁ r)
    (step : ∀ w k, exec (c' ++ k) 0 (w :: s₁) = exec k 0 (w :: s)) :
    Simulates m (c ++ c') s₀ s r := by
  match r, h with
  | .ok _, ⟨w, hr, h⟩ => exact ⟨w, hr, fun k => by rw [List.append_assoc, h, step]⟩
  | .error (.fail _), h => exact fun hf k => by rw [List.append_assoc, h hf]
  | .error .stuck, _ => trivial

/-- Nothing runs after a failure. -/
theorem Simulates.fail {m : Mode} {c : Code} {s₀ s : Stack} {t : Stop}
    (h : Simulates m c s₀ s (.error t)) (c' : Code) (s' : Stack) :
    Simulates m (c ++ c') s₀ s' (.error t) := by
  match t, h with
  | .fail _, h => exact fun hf k => by rw [List.append_assoc, h hf]
  | .stuck, _ => trivial

theorem simulates_arith (m : Mode) (op : ArithOp) (x y : Word) (s : Stack) :
    Simulates m (op.code m) (y :: x :: s) s
      (match op.eval x y with
        | .ok z => .ok (.uint z)
        | .error f => .error (.fail f)) := by
  match h : op.eval x y, m with
  | .ok z, .guarded => exact ⟨z, .uint z, fun k => by rw [exec_arith_guarded, h]⟩
  | .ok z, .erased => exact ⟨z, .uint z, fun k => exec_arith_erased op x y z h k s⟩
  | .error f, .guarded => exact fun _ k => by rw [exec_arith_guarded, h]
  | .error f, .erased =>
    intro hf
    have := hf rfl
    rw [arith_failure_is_obligation h] at this
    cases this

theorem exec_jumpIfZero (n : Nat) (c : Code) (b : Bool) (s : Stack) :
    exec (.jumpIfZero n :: c) 0 (ofBool b :: s) = if b then exec c 0 s else exec c n s := by
  cases b <;> simp [exec, ofBool]

theorem exec_branch (ct ce : Code) (k : Code) (b : Bool) (s : Stack) :
    exec ((.jumpIfZero (ct.length + 1) :: (ct ++ (.jump ce.length :: ce))) ++ k) 0 (ofBool b :: s) =
      if b then exec (ct ++ (.jump ce.length :: (ce ++ k))) 0 s else exec (ce ++ k) 0 s := by
  simp only [List.cons_append, List.append_assoc, exec_jumpIfZero, exec_skip_succ]

mutual

/-- The code of an expression simulates it, on any stack that has the values
of its names. No type is needed: a stuck expression has no claim. -/
theorem compile_simulates (m : Mode) : (e : Expr) → {Δ : Layout} → {ρ : Env} → {s : Stack} →
    {c : Code} → compile m Δ e = some c → Matches Δ ρ s → Simulates m c s s (eval ρ e)
  | .uint n, _, _, _, _, h, _ => by
    cases h; exact ⟨n, .uint n, fun k => rfl⟩
  | .bool b, _, _, _, _, h, _ => by
    cases h; exact ⟨_, .bool b, fun k => rfl⟩
  | .unit, _, _, _, _, h, _ => by
    cases h; exact ⟨0, .unit, fun k => rfl⟩
  | .var x, Δ, ρ, s, _, h, hm => by
    simp only [compile, Option.bind_eq_bind, Option.bind_eq_some_iff, Option.some.injEq] at h
    obtain ⟨i, hi, rfl⟩ := h
    unfold eval
    split
    · rename_i v hv
      obtain ⟨j, w, hj, hs, hr⟩ := hm x v hv
      rw [hi] at hj; cases hj
      exact ⟨w, hr, fun k => by simp [exec, hs]⟩
    · trivial
  | .arith op a b, _, ρ, s, _, h, hm => by
    simp only [compile, Option.bind_eq_bind, Option.bind_eq_some_iff, Option.some.injEq] at h
    obtain ⟨ca, ha, cb, hb, rfl⟩ := h
    have iha := compile_simulates m a ha hm
    unfold eval
    split
    · rename_i t e; rw [e] at iha; exact iha.fail _ _
    · rename_i x e; rw [e] at iha
      obtain ⟨w, hr, ea⟩ := iha
      cases hr
      refine Simulates.seq (s₁ := x :: s) ?_ ea
      have ihb := compile_simulates m b hb (hm.push x)
      split
      · rename_i t e; rw [e] at ihb; exact ihb.fail _ _
      · rename_i y e; rw [e] at ihb
        obtain ⟨w, hr, eb⟩ := ihb
        cases hr
        exact (simulates_arith m op x y s).seq eb
      · trivial
    · trivial
  | .cmp op a b, _, ρ, s, _, h, hm => by
    simp only [compile, Option.bind_eq_bind, Option.bind_eq_some_iff, Option.some.injEq] at h
    obtain ⟨ca, ha, cb, hb, rfl⟩ := h
    have iha := compile_simulates m a ha hm
    unfold eval
    split
    · rename_i t e; rw [e] at iha; exact iha.fail _ _
    · rename_i x e; rw [e] at iha
      obtain ⟨w, hr, ea⟩ := iha
      cases hr
      refine Simulates.seq (s₁ := x :: s) ?_ ea
      have ihb := compile_simulates m b hb (hm.push x)
      split
      · rename_i t e; rw [e] at ihb; exact ihb.fail _ _
      · rename_i y e; rw [e] at ihb
        obtain ⟨w, hr, eb⟩ := ihb
        cases hr
        exact ⟨_, .bool _, fun k => by rw [List.append_assoc, eb, exec_cmp]⟩
      · trivial
    · trivial
  | .eq a b, _, ρ, s, _, h, hm => by
    simp only [compile, Option.bind_eq_bind, Option.bind_eq_some_iff, Option.some.injEq] at h
    obtain ⟨ca, ha, cb, hb, rfl⟩ := h
    have iha := compile_simulates m a ha hm
    unfold eval
    split
    · rename_i t e; rw [e] at iha; exact iha.fail _ _
    · rename_i v e; rw [e] at iha
      obtain ⟨x, hx, ea⟩ := iha
      refine Simulates.seq (s₁ := x :: s) ?_ ea
      have ihb := compile_simulates m b hb (hm.push x)
      split
      · rename_i t e; rw [e] at ihb; exact ihb.fail _ _
      · rename_i u e; rw [e] at ihb
        obtain ⟨y, hy, eb⟩ := ihb
        split
        · rename_i r hr
          refine ⟨_, .bool r, fun k => ?_⟩
          rw [List.append_assoc, eb]
          simp [exec, Instr.binary, represents_equal hx hy hr]
        · trivial
  | .not a, _, ρ, s, _, h, hm => by
    simp only [compile, Option.bind_eq_bind, Option.bind_eq_some_iff, Option.some.injEq] at h
    obtain ⟨ca, ha, rfl⟩ := h
    have iha := compile_simulates m a ha hm
    unfold eval
    split
    · rename_i t e; rw [e] at iha; exact iha.fail _ _
    · rename_i x e; rw [e] at iha
      obtain ⟨w, hr, ea⟩ := iha
      cases hr
      refine ⟨_, .bool _, fun k => ?_⟩
      rw [List.append_assoc, ea]
      cases x <;> simp [exec, ofBool]
    · trivial
  | .and a b, _, ρ, s, _, h, hm => by
    simp only [compile, Option.bind_eq_bind, Option.bind_eq_some_iff, Option.some.injEq] at h
    obtain ⟨ca, ha, cb, hb, rfl⟩ := h
    have iha := compile_simulates m a ha hm
    unfold eval
    split
    · rename_i t e; rw [e] at iha; exact iha.fail _ _
    · rename_i e; rw [e] at iha
      obtain ⟨w, hr, ea⟩ := iha
      cases hr
      refine ⟨_, .bool false, fun k => ?_⟩
      rw [List.append_assoc, ea]
      simp only [List.cons_append, List.append_assoc, List.nil_append, exec_jumpIfZero,
        exec_skip_succ]
      rfl
    · rename_i e; rw [e] at iha
      obtain ⟨w, hr, ea⟩ := iha
      cases hr
      have ihb := compile_simulates m b hb hm
      have tidy := ihb.before (c' := [.jump 1, .push 0]) (s := s) (fun w k => rfl)
      have ok := tidy.after (s₀ := s)
        (c' := ca ++ (.jumpIfZero (cb.length + 1) :: (cb ++ [.jump 1, .push 0])))
        (fun k => by
          rw [List.append_assoc, ea]
          simp [exec_jumpIfZero])
      split
      · rename_i t e; rw [e] at ok; exact ok
      · rename_i y e; rw [e] at ok; exact ok
      · trivial
    · trivial
  | .or a b, _, ρ, s, _, h, hm => by
    simp only [compile, Option.bind_eq_bind, Option.bind_eq_some_iff, Option.some.injEq] at h
    obtain ⟨ca, ha, cb, hb, rfl⟩ := h
    have iha := compile_simulates m a ha hm
    unfold eval
    split
    · rename_i t e; rw [e] at iha; exact iha.fail _ _
    · rename_i e; rw [e] at iha
      obtain ⟨w, hr, ea⟩ := iha
      cases hr
      refine ⟨_, .bool true, fun k => ?_⟩
      rw [List.append_assoc, ea]
      simp only [List.cons_append, exec_jumpIfZero, exec, exec_skip]
      rfl
    · rename_i e; rw [e] at iha
      obtain ⟨w, hr, ea⟩ := iha
      cases hr
      have ihb := compile_simulates m b hb hm
      have ok := ihb.after (s₀ := s)
        (c' := ca ++ (.jumpIfZero 2 :: .push 1 :: .jump cb.length :: cb))
        (fun k => by
          rw [List.append_assoc, ea]
          simp [exec_jumpIfZero, exec])
      split
      · rename_i t e; rw [e] at ok; exact ok
      · rename_i y e; rw [e] at ok; exact ok
      · trivial
    · trivial
  | .ite g t f, _, ρ, s, _, h, hm => by
    simp only [compile, Option.bind_eq_bind, Option.bind_eq_some_iff, Option.some.injEq] at h
    obtain ⟨cg, hg, ct, ht, cf, hf, rfl⟩ := h
    have ihg := compile_simulates m g hg hm
    unfold eval
    split
    · rename_i t e; rw [e] at ihg; exact ihg.fail _ _
    · rename_i e; rw [e] at ihg
      obtain ⟨w, hr, eg⟩ := ihg
      cases hr
      have iht := compile_simulates m t ht hm
      have tidy := iht.before (c' := .jump cf.length :: cf) (s := s)
        (fun w k => by simp only [List.cons_append, exec]; exact exec_skip cf k _)
      refine tidy.after (fun k => ?_)
      rw [List.append_assoc, eg, exec_branch]
      simp
    · rename_i e; rw [e] at ihg
      obtain ⟨w, hr, eg⟩ := ihg
      cases hr
      refine (compile_simulates m f hf hm).after (fun k => ?_)
      rw [List.append_assoc, eg, exec_branch]
      simp
    · trivial
  | .letE x a b, _, ρ, s, _, h, hm => by
    simp only [compile, Option.bind_eq_bind, Option.bind_eq_some_iff, Option.some.injEq] at h
    obtain ⟨ca, ha, cb, hb, rfl⟩ := h
    have iha := compile_simulates m a ha hm
    unfold eval
    split
    · rename_i t e; rw [e] at iha; exact iha.fail _ _
    · rename_i v e; rw [e] at iha
      obtain ⟨w, hr, ea⟩ := iha
      have ihb := compile_simulates m b hb (hm.bind hr)
      have tidy := ihb.before (c' := [.slide 1]) (s := s) (fun u k => rfl)
      exact tidy.seq ea
  | .assertE g b, _, ρ, s, _, h, hm => by
    simp only [compile, Option.bind_eq_bind, Option.bind_eq_some_iff, Option.some.injEq] at h
    obtain ⟨cg, hg, cb, hb, rfl⟩ := h
    have ihg := compile_simulates m g hg hm
    have ihb := compile_simulates m b hb hm
    unfold eval
    split
    · rename_i t e; rw [e] at ihg; exact ihg.fail _ _
    · rename_i e; rw [e] at ihg
      obtain ⟨w, hr, eg⟩ := ihg
      cases hr
      refine ihb.after (fun k => ?_)
      cases m
      · rw [List.append_assoc, eg, List.append_assoc, claim, exec_require]; rfl
      · rw [List.append_assoc, eg]; rfl
    · rename_i e; rw [e] at ihg
      obtain ⟨w, hr, eg⟩ := ihg
      cases hr
      intro hf k
      cases m
      · rw [List.append_assoc, eg, List.append_assoc, claim, exec_require]; rfl
      · cases hf rfl
    · trivial
  | .checkE g b, _, ρ, s, _, h, hm => by
    simp only [compile, Option.bind_eq_bind, Option.bind_eq_some_iff, Option.some.injEq] at h
    obtain ⟨cg, hg, cb, hb, rfl⟩ := h
    have ihg := compile_simulates m g hg hm
    have ihb := compile_simulates m b hb hm
    unfold eval
    split
    · rename_i t e; rw [e] at ihg; exact ihg.fail _ _
    · rename_i e; rw [e] at ihg
      obtain ⟨w, hr, eg⟩ := ihg
      cases hr
      refine ihb.after (fun k => ?_)
      rw [List.append_assoc, eg, List.append_assoc, exec_require]; rfl
    · rename_i e; rw [e] at ihg
      obtain ⟨w, hr, eg⟩ := ihg
      cases hr
      intro _ k
      rw [List.append_assoc, eg, List.append_assoc, exec_require]; rfl
    · trivial
  | .call args b, _, ρ, s, _, h, hm => by
    simp only [compile, Option.bind_eq_bind, Option.bind_eq_some_iff,
      Option.ite_none_right_eq_some, Option.some.injEq] at h
    obtain ⟨ca, ha, cb, hb, hn, rfl⟩ := h
    have iha := compileArgs_simulates m args ha hm
    unfold eval
    split
    · rename_i t e; rw [e] at iha
      match t, iha with
      | .fail _, h => exact fun hf k => by rw [List.append_assoc, h hf]
      | .stuck, _ => trivial
    · rename_i vs e; rw [e] at iha
      obtain ⟨ws, hr, ea⟩ := iha
      have keys := evalFields_keys args e
      rw [← keys] at hb hn ⊢
      have ihb := compile_simulates m b hb (Matches.body hr hn s)
      have tidy := ihb.before (c' := [.slide (vs.map Prod.fst).length]) (s := s) (fun u k => by
        have : (vs.map Prod.fst).length = ws.reverse.length := by simp [hr.length]
        rw [this]
        simp only [List.cons_append, List.nil_append, exec, List.drop_left])
      exact tidy.seq ea

theorem compileArgs_simulates (m : Mode) : (fs : Fields) → {Δ : Layout} → {ρ : Env} →
    {s : Stack} → {c : Code} → compileArgs m Δ fs = some c → Matches Δ ρ s →
    SimulatesAll m c s (evalFields ρ fs)
  | .nil, _, _, _, _, h, _ => by
    cases h; exact ⟨[], .nil, fun k => rfl⟩
  | .cons x a fs, _, ρ, s, _, h, hm => by
    simp only [compileArgs, Option.bind_eq_bind, Option.bind_eq_some_iff, Option.some.injEq] at h
    obtain ⟨ca, ha, cs, hs, rfl⟩ := h
    have iha := compile_simulates m a ha hm
    unfold evalFields
    split
    · rename_i t e; rw [e] at iha
      match t, iha with
      | .fail _, h => exact fun hf k => by rw [List.append_assoc, h hf]
      | .stuck, _ => trivial
    · rename_i v e; rw [e] at iha
      obtain ⟨w, hr, ea⟩ := iha
      have ihs := compileArgs_simulates m fs hs (hm.push w)
      split
      · rename_i t e; rw [e] at ihs
        match t, ihs with
        | .fail _, h => exact fun hf k => by rw [List.append_assoc, ea, h hf]
        | .stuck, _ => trivial
      · rename_i vs e; rw [e] at ihs
        obtain ⟨ws, hrs, es⟩ := ihs
        exact ⟨w :: ws, .cons hr hrs, fun k => by rw [List.append_assoc, ea, es]; simp⟩

end

end Verum
