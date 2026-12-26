import Verum.Proofs.Arithmetic
import Verum.Protocol.Transitions

/-!
# `examples/verum/12-agent-coordination`

Three agents agree on a job, in the shape of ERC-8001: propose, accept, ready,
execute, cancel. The program is an example for learning, and does not
implement the standard. Neither does this model of it.

The theorems keep five things apart:

* **acceptance**: a worker has agreed (`one`, `two`);
* **authority**: who may make a call (`allows`);
* **execution**: the step to `executed`;
* **settlement**: that everybody who is to be paid takes the payment, which
  depends on them (`Recipients`), and is never assumed without saying so;
* **liveness**: that something happens in the end, which is not proved, and
  `no_liveness` shows that it is false without an assumption.
-/

namespace Verum.Coordination

open Protocol

inductive Phase where
  | proposed | ready | executed | cancelled
  deriving Repr, DecidableEq

/-- `fn open(p: Phase) -> Bool` -/
def Phase.isOpen : Phase → Bool
  | .proposed | .ready => true
  | _ => false

structure State where
  proposer : Address
  first : Address
  second : Address
  /-- Paid to each worker. -/
  share : Word
  /-- The number of a block. -/
  deadline : Word
  phase : Phase
  /-- The first worker has accepted. -/
  one : Bool
  /-- The second worker has accepted. -/
  two : Bool
  deriving Repr

inductive Action where
  /-- `Worker.accept()` -/
  | accept
  /-- `Agent.execute()` -/
  | execute
  /-- `Agent.cancel()` -/
  | cancel
  /-- The step of the proposer after the deadline. -/
  | expire
  deriving Repr, DecidableEq

inductive Answer where
  | bool (b : Bool)
  | unit
  deriving Repr, DecidableEq

/-- What follows the loop: `if executed(phase) { ... } else { ... }`. -/
def settle (s : State) (answer : Answer) (phase : Phase) : Except Failure (Response State Answer) :=
  let next := { s with phase := phase }
  if phase = .executed then
    if s.one && s.two then
      .ok ⟨[(s.first, s.share.toNat), (s.second, s.share.toNat)], answer, next⟩
    else .error .assertion
  else
    match checkedMul 2 s.share with
    | .error f => .error f
    | .ok n => .ok ⟨[(s.proposer, n.toNat)], answer, next⟩

def contract : Contract State Action Answer where
  terminal s := !s.phase.isOpen
  -- `within absoluteTime(deadline)`
  timely
    | s, .expire, time => decide (s.deadline.toNat ≤ time)
    | s, _, time => decide (time < s.deadline.toNat)
  allows
    | s, .accept, caller => decide (caller = s.first) || decide (caller = s.second)
    | _, .execute, _ => true
    | s, .cancel, caller | s, .expire, caller => decide (caller = s.proposer)
  checks
    | s, .execute => if s.phase = .ready then .ok () else .error .check
    | s, .cancel => if s.phase = .ready then .error .check else .ok ()
    | _, _ => .ok ()
  price _ _ := 0
  body
    | s, .accept, caller =>
      let one := s.one || decide (caller = s.first)
      let two := s.two || decide (caller = s.second)
      .ok ⟨[], .bool (one && two),
        { s with phase := if one && two then .ready else .proposed, one := one, two := two }⟩
    | s, .execute, _ => settle s .unit .executed
    | s, .cancel, _ | s, .expire, _ => settle s .unit .cancelled

/-- After `Proposer publishes ... checking { ... } paying 2 * share`. -/
structure Init (w : World State) : Prop where
  phase : w.state.phase = .proposed
  one : w.state.one = false
  two : w.state.two = false
  different : w.state.first ≠ w.state.second
  small : 2 * w.state.share.toNat ≤ uintMax
  funded : w.ledger.held = 2 * w.state.share.toNat

/-- The invariants of the program, and what its checks established. -/
structure Invariant (w : World State) : Prop where
  different : w.state.first ≠ w.state.second
  small : 2 * w.state.share.toNat ≤ uintMax
  /-- `invariant (if ready(phase) or executed(phase) { one and two } else { true })` -/
  accepted : w.state.phase = .ready ∨ w.state.phase = .executed →
    w.state.one = true ∧ w.state.two = true
  /-- The other direction, which the program does not state. -/
  proposed : w.state.phase = .proposed → ¬ (w.state.one = true ∧ w.state.two = true)
  /-- `invariant balance() == 2 * share`, while the loop runs. -/
  held : w.state.phase.isOpen = true → w.ledger.held = 2 * w.state.share.toNat
  /-- Nothing is left at the end. -/
  settled : w.state.phase.isOpen = false → w.ledger.held = 0

abbrev Reachable := contract.Reachable Init

theorem init_invariant {w : World State} (h : Init w) : Invariant w where
  different := h.different
  small := h.small
  accepted := by simp [h.phase]
  proposed := by simp [h.one]
  held _ := h.funded
  settled := by simp [h.phase, Phase.isOpen]

private theorem double {s : Word} (h : 2 * s.toNat ≤ uintMax) :
    ∃ n, checkedMul 2 s = .ok n ∧ n.toNat = 2 * s.toNat :=
  checkedMul_ok (x := 2) (y := s) h

/-! ## What each accepted call does -/

/-- **Acceptance.** Only a worker accepts, and only for itself. -/
theorem accept_effect {env : Recipients} {w w' : World State} {m : Msg} {r : Receipt Answer}
    (h : contract.Step env w .accept m w' r) :
    (m.caller = w.state.first ∨ m.caller = w.state.second) ∧
    m.time < w.state.deadline.toNat ∧ m.value = 0 ∧ r.transfers = [] ∧
    w'.state = { w.state with
      phase := if (w.state.one || decide (m.caller = w.state.first)) &&
          (w.state.two || decide (m.caller = w.state.second)) then .ready else .proposed
      one := w.state.one || decide (m.caller = w.state.first)
      two := w.state.two || decide (m.caller = w.state.second) } := by
  cases h with
  | mk _ ht ha _ hv _ hb _ _ =>
    simp only [contract, decide_eq_true_eq, Bool.or_eq_true] at ht ha hv hb
    cases hb
    exact ⟨ha, ht, hv, rfl, rfl⟩

/-- **Execution.** It happens in the phase `ready`, before the deadline, and
pays each worker its share. -/
theorem execute_effect {env : Recipients} {w w' : World State} {m : Msg} {r : Receipt Answer}
    (h : contract.Step env w .execute m w' r) :
    w.state.phase = .ready ∧ w.state.one = true ∧ w.state.two = true ∧
    m.time < w.state.deadline.toNat ∧ m.value = 0 ∧
    r.transfers = [(w.state.first, w.state.share.toNat), (w.state.second, w.state.share.toNat)] ∧
    w'.state = { w.state with phase := .executed } ∧ w'.ledger.held = 0 := by
  cases h with
  | mk _ ht _ hc hv _ hb _ hl =>
    simp only [contract, decide_eq_true_eq] at ht hc hv hb
    split at hc
    · rename_i hp
      simp only [settle, _root_.ite_true] at hb
      split at hb
      · rename_i ho
        simp only [Bool.and_eq_true] at ho
        cases hb
        exact ⟨hp, ho.1, ho.2, ht, hv, rfl, rfl, hl rfl⟩
      · cases hb
    · cases hc

private theorem refund_effect {s : State} {b : Response State Answer}
    (small : 2 * s.share.toNat ≤ uintMax) (h : settle s .unit .cancelled = .ok b) :
    b.transfers = [(s.proposer, 2 * s.share.toNat)] ∧ b.next = { s with phase := .cancelled } := by
  obtain ⟨n, hn, en⟩ := double small
  simp only [settle, reduceCtorEq, _root_.ite_false, hn] at h
  cases h
  exact ⟨by rw [en], rfl⟩

/-- **Cancellation.** Only the proposer cancels, only before both workers have
accepted, and gets everything back. -/
theorem cancel_effect {env : Recipients} {w w' : World State} {m : Msg} {r : Receipt Answer}
    (small : 2 * w.state.share.toNat ≤ uintMax) (h : contract.Step env w .cancel m w' r) :
    m.caller = w.state.proposer ∧ w.state.phase = .proposed ∧
    m.time < w.state.deadline.toNat ∧ m.value = 0 ∧
    r.transfers = [(w.state.proposer, 2 * w.state.share.toNat)] ∧
    w'.state = { w.state with phase := .cancelled } ∧ w'.ledger.held = 0 := by
  cases h with
  | mk ho ht ha hc hv _ hb _ hl =>
    simp only [contract, decide_eq_true_eq] at ht ha hv hb
    obtain ⟨e, n⟩ := refund_effect small hb
    have hp : w.state.phase = .proposed := by
      cases hp : w.state.phase <;>
        simp [contract, hp, Phase.isOpen] at hc ho ⊢
    exact ⟨ha, hp, ht, hv, e, n, hl (by simp [contract, n, Phase.isOpen])⟩

/-- **Expiry.** From the block of the deadline on, the proposer gets
everything back, also if both workers have accepted. -/
theorem expire_effect {env : Recipients} {w w' : World State} {m : Msg} {r : Receipt Answer}
    (small : 2 * w.state.share.toNat ≤ uintMax) (h : contract.Step env w .expire m w' r) :
    m.caller = w.state.proposer ∧ w.state.deadline.toNat ≤ m.time ∧ m.value = 0 ∧
    r.transfers = [(w.state.proposer, 2 * w.state.share.toNat)] ∧
    w'.state = { w.state with phase := .cancelled } ∧ w'.ledger.held = 0 := by
  cases h with
  | mk _ ht ha _ hv _ hb _ hl =>
    simp only [contract, decide_eq_true_eq] at ht ha hv hb
    obtain ⟨e, n⟩ := refund_effect small hb
    exact ⟨ha, ht, hv, e, n, hl (by simp [contract, n, Phase.isOpen])⟩

/-! ## Safety, in every world that can be reached -/

theorem step_invariant {env : Recipients} {w w' : World State} {a : Action} {m : Msg}
    {r : Receipt Answer} (inv : Invariant w) (h : contract.Step env w a m w' r) :
    Invariant w' := by
  have small := inv.small
  have done : ∀ {p : Phase}, w'.state = { w.state with phase := p } → p.isOpen = false →
      (p = .executed → w.state.one = true ∧ w.state.two = true) → w'.ledger.held = 0 →
      Invariant w' := by
    intro p e hp hx hl
    refine ⟨by simpa [e] using inv.different, by simpa [e] using small, ?_, ?_, ?_, fun _ => hl⟩
    · rw [e]
      rintro (k | k)
      · simp only at k; subst k; cases hp
      · exact hx k
    · rw [e]; intro k; simp only at k; subst k; cases hp
    · rw [e]; intro k; simp only [hp] at k; cases k
  cases a with
  | accept =>
    have held := h.held
    have hopen : w.state.phase.isOpen = true := by
      cases h with | mk ho => simpa [contract] using ho
    obtain ⟨_, _, hv, ht, e⟩ := accept_effect h
    rw [ht, hv, inv.held hopen] at held
    refine ⟨by simpa [e] using inv.different, by simpa [e] using small, ?_, ?_, ?_, ?_⟩
    · rw [e]
      simp only
      split
      · rename_i k; intro _; simpa only [Bool.and_eq_true] using k
      · simp
    · rw [e]
      simp only
      split
      · simp
      · rename_i k; intro _; simpa only [Bool.and_eq_true] using k
    · intro _; rw [e]; simpa [Transfers.total] using held
    · rw [e]; simp only; split <;> simp [Phase.isOpen]
  | execute =>
    obtain ⟨_, ho, ht, _, _, _, e, hl⟩ := execute_effect h
    exact done e rfl (fun _ => ⟨ho, ht⟩) hl
  | cancel =>
    obtain ⟨_, _, _, _, _, e, hl⟩ := cancel_effect small h
    exact done e rfl (fun k => nomatch k) hl
  | expire =>
    obtain ⟨_, _, _, _, e, hl⟩ := expire_effect small h
    exact done e rfl (fun k => nomatch k) hl

theorem reachable_invariant {w : World State} (h : Reachable w) : Invariant w :=
  h.invariant (fun _ => init_invariant) fun _ _ _ _ _ _ => step_invariant

/-- **Ready means that both accepted.** -/
theorem ready_accepted {w : World State} (h : Reachable w) (p : w.state.phase = .ready) :
    w.state.one = true ∧ w.state.two = true := (reachable_invariant h).accepted (.inl p)

/-- **Executed means that both accepted.** -/
theorem executed_accepted {w : World State} (h : Reachable w) (p : w.state.phase = .executed) :
    w.state.one = true ∧ w.state.two = true := (reachable_invariant h).accepted (.inr p)

/-- **Only a ready job is executed.** -/
theorem execution_needs_ready {env : Recipients} {w w' : World State} {a : Action} {m : Msg}
    {r : Receipt Answer} (h : contract.Step env w a m w' r)
    (small : 2 * w.state.share.toNat ≤ uintMax) (p : w'.state.phase = .executed) :
    a = .execute ∧ w.state.phase = .ready := by
  cases a with
  | accept => rw [(accept_effect h).2.2.2.2] at p; simp only at p; split at p <;> cases p
  | execute => exact ⟨rfl, (execute_effect h).1⟩
  | cancel => rw [(cancel_effect small h).2.2.2.2.2.1] at p; cases p
  | expire => rw [(expire_effect small h).2.2.2.2.1] at p; cases p

/-- **Nothing follows the end.** -/
theorem terminal_no_step {env : Recipients} {w w' : World State} {a : Action} {m : Msg}
    {r : Receipt Answer} (p : w.state.phase = .executed ∨ w.state.phase = .cancelled) :
    ¬ contract.Step env w a m w' r :=
  Contract.terminal_no_step (by rcases p with p | p <;> simp [contract, p, Phase.isOpen])

/-- **The reward is held until the end, and nothing is left then.** -/
theorem reward_accounting {w : World State} (h : Reachable w) :
    w.ledger.held = if w.state.phase.isOpen then 2 * w.state.share.toNat else 0 := by
  have inv := reachable_invariant h
  cases p : w.state.phase.isOpen with
  | true => simpa using inv.held p
  | false => simpa using inv.settled p

/-- **Settlement**: if the execution is accepted, each worker has one share
more. That it is accepted needs both to take the payment. -/
theorem execution_pays {env : Recipients} {w w' : World State} {m : Msg} {r : Receipt Answer}
    (reach : Reachable w) (h : contract.Step env w .execute m w' r) :
    w'.ledger.accounts w.state.first = w.ledger.accounts w.state.first + w.state.share.toNat ∧
    w'.ledger.accounts w.state.second = w.ledger.accounts w.state.second + w.state.share.toNat ∧
    env w.state.first w.state.share.toNat = true ∧
    env w.state.second w.state.share.toNat = true := by
  have ne := (reachable_invariant reach).different
  obtain ⟨_, _, _, _, hv, ht, _, _⟩ := execute_effect h
  cases h with
  | mk _ _ _ _ _ _ _ hp _ =>
    simp only at ht
    rw [ht, hv] at hp
    cases hp with
    | cons _ h₁ hp => cases hp with
      | cons _ h₂ hp =>
        cases hp
        simp [Ledger.send, Ledger.receive, ne, ne.symm, h₁, h₂]

/-- **No obligation can fail** in a world that can be reached, as `reachc`
proves of the program. -/
theorem no_fault {w : World State} (h : Reachable w) (env : Recipients) (a : Action) (m : Msg)
    (f : Fault) : contract.call env w a m ≠ .fault f := by
  have inv := reachable_invariant h
  obtain ⟨n, hn, en⟩ := double inv.small
  cases ho : w.state.phase.isOpen with
  | false => simp [Contract.call, contract, ho]
  | true =>
    have held := inv.held ho
    have refund : ∀ l : Ledger, l.held = w.ledger.held →
        payAll env [(w.state.proposer, n.toNat)] l = .error .refused ∨
        ∃ l', payAll env [(w.state.proposer, n.toNat)] l = .ok l' ∧ l'.held = 0 := by
      intro l hl
      have h₁ : n.toNat ≤ l.held := by omega
      have h₂ : l.held - n.toNat = 0 := by omega
      by_cases hp : env w.state.proposer n.toNat = true
      · exact .inr ⟨l.send w.state.proposer n.toNat, by simp [payAll, hp, h₁], h₂⟩
      · exact .inl (by simp [payAll, hp, h₁])
    have reward : ∀ l : Ledger, l.held = w.ledger.held →
        payAll env [(w.state.first, w.state.share.toNat), (w.state.second, w.state.share.toNat)] l
          = .error .refused ∨
        ∃ l', payAll env [(w.state.first, w.state.share.toNat),
          (w.state.second, w.state.share.toNat)] l = .ok l' ∧ l'.held = 0 := by
      intro l hl
      have h₁ : w.state.share.toNat ≤ l.held := by omega
      have h₂ : w.state.share.toNat ≤ l.held - w.state.share.toNat := by omega
      have h₃ : l.held - w.state.share.toNat - w.state.share.toNat = 0 := by omega
      by_cases hp : env w.state.first w.state.share.toNat = true
      · by_cases hq : env w.state.second w.state.share.toNat = true
        · exact .inr ⟨_, by simp [payAll, hp, hq, h₁, Ledger.send, h₂]; rfl, h₃⟩
        · exact .inl (by simp [payAll, hp, hq, h₁, Ledger.send, h₂])
      · exact .inl (by simp [payAll, hp, h₁])
    intro k
    unfold Contract.call at k
    split at k; · cases k
    split at k; · cases k
    split at k; · cases k
    split at k
    · rename_i f' hc
      cases a <;> simp only [contract] at hc <;> (try cases hc) <;>
        split at hc <;> cases hc <;> cases k
    split at k; · cases k
    split at k; · cases k
    rename_i hc _ _
    have hl : (w.ledger.receive m.caller m.value).held = w.ledger.held := by
      have : m.value = 0 := by simpa [contract] using ‹¬ m.value ≠ _›
      simp [Ledger.receive, this]
    cases a with
    | accept => simp [contract, payAll] at k; split at k <;> simp [Phase.isOpen] at k
    | execute =>
      have hp : w.state.phase = .ready := by
        simp only [contract] at hc
        split at hc
        · assumption
        · cases hc
      obtain ⟨h₁, h₂⟩ := inv.accepted (.inl hp)
      simp only [contract, settle, h₁, h₂, Bool.and_self, _root_.ite_true] at k
      rcases reward _ hl with e | ⟨l', e, hz⟩
      · rw [e] at k; cases k
      · rw [e] at k; simp [hz] at k
    | cancel | expire =>
      simp only [contract, settle, reduceCtorEq, _root_.ite_false, hn] at k
      rcases refund _ hl with e | ⟨l', e, hz⟩
      · rw [e] at k; cases k
      · rw [e] at k; simp [hz] at k

/-! ## Liveness is another matter -/

/-- A ready job can be executed by anybody, **if** it is before the deadline
and both workers take the payment. That somebody does so is not claimed. -/
theorem execute_enabled {w : World State} (h : Reachable w) (p : w.state.phase = .ready)
    {env : Recipients} (takes : ∀ a n, env a n = true) (caller : Address) {time : Nat}
    (early : time < w.state.deadline.toNat) :
    ∃ w' r, contract.Step env w .execute ⟨caller, 0, time⟩ w' r := by
  have inv := reachable_invariant h
  obtain ⟨h₁, h₂⟩ := inv.accepted (.inl p)
  have held := inv.held (by simp [p, Phase.isOpen])
  refine ⟨_, _, .mk (b := ⟨[(w.state.first, w.state.share.toNat),
    (w.state.second, w.state.share.toNat)], .unit, { w.state with phase := .executed }⟩)
    (by simp [contract, p, Phase.isOpen]) (by simpa [contract] using early) rfl
    (by simp [contract, p]) rfl (Nat.zero_le _) (by simp [contract, settle, h₁, h₂])
    (.cons ?_ (takes _ _) (.cons ?_ (takes _ _) .nil)) (fun _ => ?_)⟩
  all_goals simp only [Ledger.receive, Ledger.send]; omega

/-- **Safety does not give liveness.** If nobody takes a payment, a job that is
proposed stays open for ever, whatever anybody calls, and the reward with it. -/
theorem no_liveness {w w' : World State} {a : Action} {m : Msg} {r : Receipt Answer}
    (inv : Invariant w) (h : contract.Step (fun _ _ => false) w a m w' r) :
    w'.state.phase.isOpen = true ∧ w'.ledger.held = w.ledger.held := by
  have refused : r.transfers = [] := by
    cases h with
    | mk _ _ _ _ _ _ _ hp _ =>
      generalize hq : Response.transfers _ = ts at hp
      cases hp with
      | nil => simp
      | cons _ no _ => cases no
  cases a with
  | accept =>
    have held := h.held
    obtain ⟨_, _, hv, _, e⟩ := accept_effect h
    constructor
    · rw [e]; simp only; split <;> rfl
    · simpa [refused, hv, Transfers.total] using held
  | execute => rw [(execute_effect h).2.2.2.2.2.1] at refused; cases refused
  | cancel => rw [(cancel_effect inv.small h).2.2.2.2.1] at refused; cases refused
  | expire => rw [(expire_effect inv.small h).2.2.2.1] at refused; cases refused

end Verum.Coordination
