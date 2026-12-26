import Verum.Core.Errors
import Verum.Protocol.Ledger

/-!
# Steps of a protocol

A `Contract` says what a Verum program with one `reduce` says of each of its
`on` cases, and of what follows its time limit. A call is tested in the order
of the reference interpreter: the state, the time, the caller, the `checking`
block, the payment; then the block of the case runs.

`Contract.Step` is the judgement, and `Contract.call` runs it.

A call that is not accepted changes nothing: the EVM undoes it. The fee that
its sender still pays is not modelled. Nor are other contracts that call back:
the emitted contract refuses that while a step runs.
-/

namespace Verum.Protocol

structure Msg where
  caller : Address
  value : Nat
  /-- The number of the block. -/
  time : Nat
  deriving Repr

/-- What the block of a case does. -/
structure Response (S R : Type) where
  transfers : Transfers
  answer : R
  next : S

structure Contract (S A R : Type) where
  /-- The program has ended. -/
  terminal : S → Bool
  timely : S → A → Nat → Bool
  /-- `by` and `allowing`. -/
  allows : S → A → Address → Bool
  /-- The `checking` block. -/
  checks : S → A → Except Failure Unit
  /-- `paying`. -/
  price : S → A → Nat
  body : S → A → Address → Except Failure (Response S R)

structure World (S : Type) where
  state : S
  ledger : Ledger

/-- What can be seen of an accepted call. -/
structure Receipt (R : Type) where
  answer : R
  transfers : Transfers
  terminated : Bool

/-- Why a call is refused when the contract runs. -/
inductive Reason where
  /-- The program has ended. -/
  | state
  | time
  | caller
  | check
  | payment
  /-- The caller does not have what it wants to pay. -/
  | funds
  /-- Somebody who is to be paid refuses. The reference interpreter assumes
  that this does not happen. -/
  | recipient
  deriving Repr, DecidableEq

/-- What the verifier must exclude. It is not an event on the chain. -/
inductive Fault where
  | obligation (f : Failure)
  /-- "balance sufficient for transfer" -/
  | overdraft
  /-- "balance zero at application exit" -/
  | leftover
  deriving Repr, DecidableEq

inductive Outcome (S R : Type) where
  | accepted (w : World S) (r : Receipt R)
  | rejected (why : Reason)
  | fault (why : Fault)

/-- The world after a call. Only an accepted one changes it. -/
def Outcome.after {S R : Type} (o : Outcome S R) (w : World S) : World S :=
  match o with
  | .accepted w' _ => w'
  | _ => w

def failed {S R : Type} (f : Failure) : Outcome S R :=
  match f.classify with
  | .refusal => .rejected .check
  | .obligation => .fault (.obligation f)

variable {S A R : Type}

/-- `Step C env w a m w' r`: in the world `w`, the call `a` with the message
`m` is accepted, and leads to `w'`. -/
inductive Contract.Step (C : Contract S A R) (env : Recipients) :
    World S → A → Msg → World S → Receipt R → Prop where
  | mk {w : World S} {a : A} {m : Msg} {b : Response S R} {l : Ledger} :
      C.terminal w.state = false →
      C.timely w.state a m.time = true →
      C.allows w.state a m.caller = true →
      C.checks w.state a = .ok () →
      m.value = C.price w.state a →
      m.value ≤ w.ledger.accounts m.caller →
      C.body w.state a m.caller = .ok b →
      Pays env b.transfers (w.ledger.receive m.caller m.value) l →
      (C.terminal b.next = true → l.held = 0) →
      Step C env w a m ⟨b.next, l⟩ ⟨b.answer, b.transfers, C.terminal b.next⟩

def Contract.call (C : Contract S A R) (env : Recipients) (w : World S) (a : A) (m : Msg) :
    Outcome S R :=
  if C.terminal w.state = true then .rejected .state
  else if C.timely w.state a m.time = false then .rejected .time
  else if C.allows w.state a m.caller = false then .rejected .caller
  else
    match C.checks w.state a with
    | .error f => failed f
    | .ok () =>
      if m.value ≠ C.price w.state a then .rejected .payment
      else if w.ledger.accounts m.caller < m.value then .rejected .funds
      else
        match C.body w.state a m.caller with
        | .error f => failed f
        | .ok b =>
          match payAll env b.transfers (w.ledger.receive m.caller m.value) with
          | .error .refused => .rejected .recipient
          | .error .overdraft => .fault .overdraft
          | .ok l =>
            if C.terminal b.next = true ∧ l.held ≠ 0 then .fault .leftover
            else .accepted ⟨b.next, l⟩ ⟨b.answer, b.transfers, C.terminal b.next⟩

theorem failed_not_accepted {f : Failure} {w : World S} {r : Receipt R} :
    (failed f : Outcome S R) ≠ .accepted w r := by
  cases f <;> simp [failed, Failure.classify]

/-- The judgement, and what runs it, agree. -/
theorem Contract.call_iff {C : Contract S A R} {env : Recipients} {w w' : World S} {a : A}
    {m : Msg} {r : Receipt R} : C.call env w a m = .accepted w' r ↔ C.Step env w a m w' r := by
  constructor
  · intro h
    unfold Contract.call at h
    split at h; · cases h
    split at h; · cases h
    split at h; · cases h
    split at h; · exact absurd h failed_not_accepted
    split at h; · cases h
    split at h; · cases h
    split at h; · exact absurd h failed_not_accepted
    split at h
    · cases h
    · cases h
    split at h; · cases h
    cases h
    rename_i h₁ h₂ h₃ _ h₄ h₅ h₆ _ _ h₇ _ _ h₈ h₉
    refine .mk (by simpa using h₁) (by simpa using h₂) (by simpa using h₃) h₄
      (by simpa using h₅) (by omega) h₇ (payAll_iff.mp h₈) fun k => ?_
    exact Decidable.byContradiction fun z => h₉ ⟨k, z⟩
  · intro h
    cases h with
    | mk h₁ h₂ h₃ h₄ h₅ h₆ h₇ h₈ h₉ =>
      have h₆' := Nat.not_lt.mpr h₆
      unfold Contract.call
      simp only [h₁, h₂, h₃, h₄, h₇, payAll_iff.mpr h₈, h₆', h₅.symm, Bool.false_eq_true,
        Bool.true_eq_false, ne_eq, not_true_eq_false, _root_.ite_false]
      rw [ite_eq_right fun k => k.2 (h₉ k.1)]

/-- A call has one outcome. -/
theorem Contract.step_deterministic {C : Contract S A R} {env : Recipients}
    {w w₁ w₂ : World S} {a : A} {m : Msg} {r₁ r₂ : Receipt R}
    (h₁ : C.Step env w a m w₁ r₁) (h₂ : C.Step env w a m w₂ r₂) : w₁ = w₂ ∧ r₁ = r₂ := by
  have := (C.call_iff.mpr h₁).symm.trans (C.call_iff.mpr h₂)
  cases this; exact ⟨rfl, rfl⟩

/-- **A rejected call changes nothing**, even if some of its payments could
have been made. -/
theorem Contract.rejected_preserves {C : Contract S A R} {env : Recipients} {w : World S}
    {a : A} {m : Msg} {why : Reason} (h : C.call env w a m = .rejected why) :
    (C.call env w a m).after w = w := by rw [h]; rfl

/-- **After the end, nothing is accepted.** -/
theorem Contract.terminal_no_step {C : Contract S A R} {env : Recipients} {w w' : World S}
    {a : A} {m : Msg} {r : Receipt R} (h : C.terminal w.state = true) :
    ¬ C.Step env w a m w' r := by
  intro k
  cases k with
  | mk h₁ => rw [h] at h₁; cases h₁

/-- What the contract holds changes by what comes in and what goes out. -/
theorem Contract.Step.held {C : Contract S A R} {env : Recipients} {w w' : World S} {a : A}
    {m : Msg} {r : Receipt R} (h : C.Step env w a m w' r) :
    w'.ledger.held + r.transfers.total = w.ledger.held + m.value := by
  cases h with
  | mk _ _ _ _ _ _ _ hp _ => exact hp.held

/-- **Conservation**: a step creates and destroys no money. -/
theorem Contract.Step.conserves {C : Contract S A R} {env : Recipients} {w w' : World S} {a : A}
    {m : Msg} {r : Receipt R} (h : C.Step env w a m w' r) {who : List Address}
    (hn : who.Nodup) (hc : m.caller ∈ who) (ht : ∀ t ∈ r.transfers, t.1 ∈ who) :
    w'.ledger.total who = w.ledger.total who := by
  cases h with
  | mk _ _ _ _ _ hf _ hp _ => rw [hp.total hn ht, Ledger.receive_total hn hc hf]

/-- Worlds after any finite sequence of accepted calls: by any callers, at any
times, with recipients that may behave differently each time. -/
inductive Contract.Reachable (C : Contract S A R) (init : World S → Prop) : World S → Prop where
  | start {w : World S} : init w → Reachable C init w
  | step {env : Recipients} {w w' : World S} {a : A} {m : Msg} {r : Receipt R} :
      Reachable C init w → C.Step env w a m w' r → Reachable C init w'

/-- An invariant that holds at the start and is kept by each step holds in
every world that can be reached. -/
theorem Contract.Reachable.invariant {C : Contract S A R} {init : World S → Prop}
    {Inv : World S → Prop} (start : ∀ w, init w → Inv w)
    (step : ∀ env w a m w' r, Inv w → C.Step env w a m w' r → Inv w') :
    ∀ {w : World S}, C.Reachable init w → Inv w
  | _, .start h => start _ h
  | _, .step h s => step _ _ _ _ _ _ (h.invariant start step) s

end Verum.Protocol
