import Verum.Protocol.History
import Verum.Examples.Treasury
import Verum.Examples.Coordination

/-!
# The two contracts, from their first step to any later one

What a step does is in `Treasury` and `Coordination`. Here the calls are any
list, by anybody, at any times, with recipients that may refuse, and with calls
that are refused among them.

As there, these are theorems about the models, which are transcribed by hand,
and not about the programs or the contracts that `reachc` emits.
-/

namespace Verum.Treasury

open Protocol

/-- What is paid out goes to the merchant. -/
theorem payments_to_merchant (w : World State) (cs : List (Attempt Action)) :
    ∀ t ∈ contract.payments w cs, t.1 = w.state.merchant := by
  induction cs generalizing w with
  | nil => intro t m; cases m
  | cons c cs ih =>
    intro t m
    simp only [Contract.payments, List.mem_append] at m
    cases h : contract.try w c with
    | accepted w' r =>
      have s := contract.call_iff.mp h
      simp only [h, Outcome.receipt?, Outcome.after] at m
      rcases m with m | m
      · cases k : c.action with
        | pay amount => rw [k] at s; rw [(pay_effect s).2.1] at m; cases m
        | spend amount =>
          rw [k] at s; rw [(spend_effect s).2.2.1] at m
          rw [List.mem_singleton.mp m]
      · rw [ih w' t m, merchant_fixed s]
    | rejected _ | fault _ =>
      simp only [h, Outcome.receipt?, Outcome.after, List.not_mem_nil, false_or] at m
      exact ih w t m

/-- **Over a whole history, what was paid in is what was paid out and what is
still there**: no sequence of calls gets more out than went in, and it all goes
to the merchant. -/
theorem lifetime_accounting {w : World State} (h : Init w) (cs : List (Attempt Action)) :
    (contract.payments w cs).total + (contract.play w cs).state.treasury.toNat =
      contract.paidIn w cs ∧
    ∀ t ∈ contract.payments w cs, t.1 = w.state.merchant := by
  refine ⟨?_, payments_to_merchant w cs⟩
  have total := contract.play_accounting w cs
  have := treasury_invariant_preserved ((Contract.Reachable.start h).play cs)
  have := h.2
  omega

end Verum.Treasury

namespace Verum.Coordination

open Protocol

private theorem share_fixed {env : Recipients} {w w' : World State} {a : Action} {m : Msg}
    {r : Receipt Answer} (inv : Invariant w) (h : contract.Step env w a m w' r) :
    w'.state.share = w.state.share ∧ m.value = 0 := by
  cases a with
  | accept => obtain ⟨_, _, hv, _, e⟩ := accept_effect h; exact ⟨by rw [e], hv⟩
  | execute => obtain ⟨_, _, _, _, hv, _, e, _⟩ := execute_effect h; exact ⟨by rw [e], hv⟩
  | cancel => obtain ⟨_, _, _, hv, _, e, _⟩ := cancel_effect inv.small h; exact ⟨by rw [e], hv⟩
  | expire => obtain ⟨_, _, hv, _, e, _⟩ := expire_effect inv.small h; exact ⟨by rw [e], hv⟩

private theorem play_share {w : World State} (h : Reachable w) (cs : List (Attempt Action)) :
    (contract.play w cs).state.share = w.state.share ∧ contract.paidIn w cs = 0 := by
  induction cs generalizing w with
  | nil => exact ⟨rfl, rfl⟩
  | cons c cs ih =>
    simp only [Contract.play, Contract.paidIn]
    cases k : contract.try w c with
    | accepted w' r =>
      have s := contract.call_iff.mp k
      obtain ⟨e, z⟩ := share_fixed (reachable_invariant h) s
      obtain ⟨e', z'⟩ := ih (.step h s)
      exact ⟨e'.trans e, by simp only [Outcome.receipt?, Outcome.after, z, z']⟩
    | rejected _ | fault _ =>
      obtain ⟨e', z'⟩ := ih h
      exact ⟨e', by simp only [Outcome.receipt?, Outcome.after, z']⟩

/-- **The reward leaves once, over a whole history**: nothing is paid while the
job is open, and when it is over exactly the reward has been, whatever was
called before and after the end. -/
theorem reward_paid_once {w : World State} (h : Init w) (cs : List (Attempt Action)) :
    (contract.payments w cs).total =
      if (contract.play w cs).state.phase.isOpen then 0 else 2 * w.state.share.toNat := by
  have total := contract.play_accounting w cs
  have reach : Reachable w := .start h
  obtain ⟨e, z⟩ := play_share reach cs
  have held := reward_accounting (reach.play cs)
  have funded := h.funded
  rw [e] at held
  split <;> simp_all <;> omega

end Verum.Coordination
