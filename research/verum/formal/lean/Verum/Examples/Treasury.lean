import Verum.Proofs.Arithmetic
import Verum.Protocol.Transitions

/-!
# `examples/verum/merchant-treasury`

Anyone may pay in; only the merchant may spend, and never more than the
treasury holds.

The theorems are about this model. What connects it to the program is a
translation by hand, and recorded traces of the reference interpreter.
-/

namespace Verum.Treasury

open Protocol

structure State where
  merchant : Address
  treasury : Word
  deriving Repr

inductive Action where
  /-- `Customer.pay(amount)` -/
  | pay (amount : Word)
  /-- `Owner.spend(amount)` -/
  | spend (amount : Word)
  deriving Repr

def contract : Contract State Action Word where
  -- `while true`
  terminal _ := false
  timely _ _ _ := true
  allows
    | _, .pay _, _ => true
    | s, .spend _, caller => decide (caller = s.merchant)
  checks
    -- `check(amount <= UInt.max - treasury)`
    | s, .pay amount =>
      match checkedSub (BitVec.ofNat 256 uintMax) s.treasury with
      | .error f => .error f
      | .ok room => if amount.toNat ≤ room.toNat then .ok () else .error .check
    -- `check(amount <= treasury)`
    | s, .spend amount => if amount.toNat ≤ s.treasury.toNat then .ok () else .error .check
  price
    | _, .pay amount => amount.toNat
    | _, .spend _ => 0
  body
    | s, .pay amount, _ =>
      match checkedAdd s.treasury amount with
      | .error f => .error f
      | .ok t => .ok ⟨[], t, { s with treasury := t }⟩
    | s, .spend amount, caller =>
      -- `assert(this == Merchant)`
      if caller = s.merchant then
        match checkedSub s.treasury amount with
        | .error f => .error f
        | .ok t => .ok ⟨[(s.merchant, amount.toNat)], t, { s with treasury := t }⟩
      else .error .assertion

/-- `Merchant publishes ()`: whoever deploys is the merchant. -/
def Init (w : World State) : Prop := w.state.treasury = 0 ∧ w.ledger.held = 0

/-- `invariant balance() == treasury` -/
def Invariant (w : World State) : Prop := w.ledger.held = w.state.treasury.toNat

abbrev Reachable := contract.Reachable Init

/-- **Initialisation.** -/
theorem init_invariant {w : World State} (h : Init w) : Invariant w := by
  simp [Invariant, h.1, h.2]

private theorem max_toNat : (BitVec.ofNat 256 uintMax).toNat = uintMax := by decide

/-- What an accepted payment does. -/
theorem pay_effect {env : Recipients} {w w' : World State} {amount : Word} {m : Msg}
    {r : Receipt Word} (h : contract.Step env w (.pay amount) m w' r) :
    m.value = amount.toNat ∧ r.transfers = [] ∧ r.answer = w'.state.treasury ∧
      w'.state.treasury.toNat = w.state.treasury.toNat + amount.toNat ∧
      w'.state.merchant = w.state.merchant := by
  cases h with
  | mk _ _ _ _ hv _ hb _ _ =>
    simp only [contract] at hv hb
    split at hb
    · cases hb
    · rename_i t ht
      cases hb
      have := arith_iff.mpr (show ArithOp.add.eval w.state.treasury amount = .ok t from ht)
      cases this with
      | add e => exact ⟨hv, rfl, rfl, e, rfl⟩

/-- **Authority and accounting.** An accepted withdrawal was called by the
merchant, pays the merchant, and lowers the treasury by as much. -/
theorem spend_effect {env : Recipients} {w w' : World State} {amount : Word} {m : Msg}
    {r : Receipt Word} (h : contract.Step env w (.spend amount) m w' r) :
    m.caller = w.state.merchant ∧ m.value = 0 ∧
      r.transfers = [(w.state.merchant, amount.toNat)] ∧ r.answer = w'.state.treasury ∧
      w'.state.treasury.toNat + amount.toNat = w.state.treasury.toNat ∧
      w'.state.merchant = w.state.merchant := by
  cases h with
  | mk _ _ ha _ hv _ hb _ _ =>
    simp only [contract, decide_eq_true_eq] at ha hv hb
    simp only [ha, _root_.ite_true] at hb
    split at hb
    · cases hb
    · rename_i t ht
      cases hb
      have := arith_iff.mpr (show ArithOp.sub.eval w.state.treasury amount = .ok t from ht)
      cases this with
      | sub e => exact ⟨ha, hv, rfl, rfl, e, rfl⟩

/-- **Only the merchant withdraws.** -/
theorem withdrawal_authority {env : Recipients} {w w' : World State} {amount : Word} {m : Msg}
    {r : Receipt Word} (h : contract.Step env w (.spend amount) m w' r) :
    m.caller = w.state.merchant := (spend_effect h).1

/-- Anybody else is refused, whatever they ask for. -/
theorem others_cannot_spend (env : Recipients) (w : World State) (amount : Word) {m : Msg}
    (h : m.caller ≠ w.state.merchant) :
    contract.call env w (.spend amount) m = .rejected .caller := by
  simp [Contract.call, contract, h]

/-- **Deposits preserve the invariant.** -/
theorem deposit_preserves {env : Recipients} {w w' : World State} {amount : Word} {m : Msg}
    {r : Receipt Word} (inv : Invariant w) (h : contract.Step env w (.pay amount) m w' r) :
    Invariant w' := by
  obtain ⟨hv, ht, _, e, _⟩ := pay_effect h
  have := h.held
  simp only [Invariant, ht, Transfers.total, List.map_nil, List.sum_nil] at *
  omega

/-- **Withdrawals preserve the invariant.** -/
theorem withdrawal_preserves {env : Recipients} {w w' : World State} {amount : Word} {m : Msg}
    {r : Receipt Word} (inv : Invariant w) (h : contract.Step env w (.spend amount) m w' r) :
    Invariant w' := by
  obtain ⟨_, hv, ht, _, e, _⟩ := spend_effect h
  have := h.held
  simp only [Invariant, ht, Transfers.total, List.map_cons, List.map_nil, List.sum_cons,
    List.sum_nil] at *
  omega

/-- **The treasury is the balance, in every world that can be reached.** -/
theorem treasury_invariant_preserved {w : World State} (h : Reachable w) :
    w.ledger.held = w.state.treasury.toNat := by
  refine h.invariant (Inv := Invariant) (fun _ => init_invariant) ?_
  intro env w a m w' r inv s
  cases a with
  | pay amount => exact deposit_preserves inv s
  | spend amount => exact withdrawal_preserves inv s

/-- The merchant is the same for ever. -/
theorem merchant_fixed {env : Recipients} {w w' : World State} {a : Action} {m : Msg}
    {r : Receipt Word} (h : contract.Step env w a m w' r) :
    w'.state.merchant = w.state.merchant := by
  cases a with
  | pay amount => exact (pay_effect h).2.2.2.2
  | spend amount => exact (spend_effect h).2.2.2.2.2

/-- **No obligation can fail** in a world that can be reached: this is what
`reachc` proves of the program with Z3, proved here of the model. -/
theorem no_fault {w : World State} (h : Reachable w) (env : Recipients) (a : Action) (m : Msg)
    (f : Fault) : contract.call env w a m ≠ .fault f := by
  have inv := treasury_invariant_preserved h
  have hmax := w.state.treasury.le_max
  cases a with
  | pay amount =>
    obtain ⟨room, hr, er⟩ := checkedSub_ok (x := BitVec.ofNat 256 uintMax) (y := w.state.treasury)
      (by rw [max_toNat]; exact hmax)
    rw [max_toNat] at er
    by_cases hc : amount.toNat ≤ room.toNat
    · obtain ⟨t, ht, _⟩ := checkedAdd_ok (x := w.state.treasury) (y := amount) (by omega)
      by_cases hv : m.value = amount.toNat
      · by_cases hf : w.ledger.accounts m.caller < m.value
        · simp [Contract.call, contract, hr, hc, hv, hv ▸ hf]
        · simp [Contract.call, contract, hr, hc, ht, hv, hv ▸ hf, payAll]
      · simp [Contract.call, contract, hr, hc, hv]
    · simp [Contract.call, contract, hr, hc, failed, Failure.classify]
  | spend amount =>
    by_cases ha : m.caller = w.state.merchant
    · by_cases hc : amount.toNat ≤ w.state.treasury.toNat
      · obtain ⟨t, ht, _⟩ := checkedSub_ok hc
        by_cases hv : m.value = 0
        · have hh : amount.toNat ≤ w.ledger.held := by omega
          by_cases hp : env w.state.merchant amount.toNat = true
          · simp [Contract.call, contract, ha, hc, ht, hv, payAll, Ledger.receive, hh, hp]
          · simp [Contract.call, contract, ha, hc, ht, hv, payAll, Ledger.receive, hh, hp]
        · simp [Contract.call, contract, ha, hc, hv]
      · simp [Contract.call, contract, ha, hc, failed, Failure.classify]
    · simp [Contract.call, contract, ha]

/-- The merchant can take everything, **if** the merchant accepts payments.
Without that assumption there is no such theorem. -/
theorem merchant_can_empty {w : World State} (h : Reachable w) {env : Recipients}
    (takes : env w.state.merchant w.state.treasury.toNat = true) (time : Nat) :
    ∃ w' r, contract.Step env w (.spend w.state.treasury) ⟨w.state.merchant, 0, time⟩ w' r ∧
      w'.ledger.held = 0 := by
  have inv := treasury_invariant_preserved h
  obtain ⟨t, ht, et⟩ := checkedSub_ok (Nat.le_refl w.state.treasury.toNat)
  refine ⟨_, _, .mk (b := ⟨[(w.state.merchant, w.state.treasury.toNat)], t, { w.state with treasury := t }⟩) rfl rfl ?_ ?_ rfl
    (Nat.zero_le _) ?_ (.cons ?_ takes .nil) (fun k => nomatch k), ?_⟩
  · simp [contract]
  · simp [contract]
  · simp [contract, ht]
  · simp [Ledger.receive, inv]
  · simp [Ledger.receive, Ledger.send, inv]

end Verum.Treasury
