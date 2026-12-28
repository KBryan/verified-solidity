import Verum.Protocol.Transitions

/-!
# Whole histories

`Step` and `Reachable` are about calls that are accepted. On a chain, calls
that are refused come between them. Here a history is any list of calls, and
`Contract.play` makes them in order.

* A call that is not accepted can be left out, wherever it is: every later call
  does the same without it (`Contract.play_skip`). The comparison with contracts
  on an EVM uses this: `scripts/verum-correspondence.py` puts calls that must
  be refused into recorded sequences, and expects the rest to stay the same.
* What is held at the end is what was held at the start, with all that came in
  and without all that went out (`Contract.play_accounting`).

This is about the model. That a refused call changes nothing is how the model
is defined, and what the EVM does; it is not proved of the EVM.
-/

namespace Verum.Protocol

variable {S A R : Type}

/-- A call, and who takes payments while it runs. -/
structure Attempt (A : Type) where
  env : Recipients
  action : A
  msg : Msg

def Contract.try (C : Contract S A R) (w : World S) (c : Attempt A) : Outcome S R :=
  C.call c.env w c.action c.msg

def Outcome.receipt? : Outcome S R → Option (Receipt R)
  | .accepted _ r => some r
  | _ => none

/-- The world after all the calls, accepted or not. -/
def Contract.play (C : Contract S A R) (w : World S) : List (Attempt A) → World S
  | [] => w
  | c :: cs => C.play ((C.try w c).after w) cs

/-- All that was paid to the contract by the calls that were accepted. -/
def Contract.paidIn (C : Contract S A R) (w : World S) : List (Attempt A) → Nat
  | [] => 0
  | c :: cs => (match (C.try w c).receipt? with | some _ => c.msg.value | none => 0) +
      C.paidIn ((C.try w c).after w) cs

/-- All the payments that the contract made, in order. -/
def Contract.payments (C : Contract S A R) (w : World S) : List (Attempt A) → Transfers
  | [] => []
  | c :: cs => (match (C.try w c).receipt? with | some r => r.transfers | none => []) ++
      C.payments ((C.try w c).after w) cs

theorem Contract.play_append {C : Contract S A R} {w : World S} {xs ys : List (Attempt A)} :
    C.play w (xs ++ ys) = C.play (C.play w xs) ys := by
  induction xs generalizing w with
  | nil => rfl
  | cons c xs ih => exact ih

theorem Contract.payments_append {C : Contract S A R} {w : World S} {xs ys : List (Attempt A)} :
    C.payments w (xs ++ ys) = C.payments w xs ++ C.payments (C.play w xs) ys := by
  induction xs generalizing w with
  | nil => rfl
  | cons c xs ih => simp only [List.cons_append, payments, play, ih, List.append_assoc]

private theorem after_of_not_accepted {o : Outcome S R} {w : World S} (h : o.receipt? = none) :
    o.after w = w := by
  cases o <;> simp_all [Outcome.receipt?, Outcome.after]

/-- **A call that is not accepted can be left out**, wherever it is: the world
at the end, and all the payments, are the same without it. -/
theorem Contract.play_skip {C : Contract S A R} {w : World S} {xs ys : List (Attempt A)}
    {c : Attempt A} (h : (C.try (C.play w xs) c).receipt? = none) :
    C.play w (xs ++ c :: ys) = C.play w (xs ++ ys) ∧
      C.payments w (xs ++ c :: ys) = C.payments w (xs ++ ys) := by
  simp only [play_append, payments_append, play, payments, h, after_of_not_accepted h,
    List.nil_append, and_self]

/-- **Accounting over a whole history**, whoever calls, whatever is refused. -/
theorem Contract.play_accounting (C : Contract S A R) (w : World S) (cs : List (Attempt A)) :
    (C.play w cs).ledger.held + (C.payments w cs).total = w.ledger.held + C.paidIn w cs := by
  induction cs generalizing w with
  | nil => rfl
  | cons c cs ih =>
    have := ih ((C.try w c).after w)
    simp only [play, payments, paidIn, Transfers.total, List.map_append, List.sum_append] at this ⊢
    cases h : C.try w c with
    | accepted w' r =>
      have held := (C.call_iff.mp h).held
      simp only [h, Outcome.after, Outcome.receipt?, Transfers.total] at this held ⊢
      omega
    | rejected _ => simp only [h, Outcome.after, Outcome.receipt?, List.map_nil, List.sum_nil] at this ⊢; omega
    | fault _ => simp only [h, Outcome.after, Outcome.receipt?, List.map_nil, List.sum_nil] at this ⊢; omega

/-- A history stays in the worlds that the other theorems are about. -/
theorem Contract.Reachable.play {C : Contract S A R} {init : World S → Prop} {w : World S}
    (h : C.Reachable init w) (cs : List (Attempt A)) : C.Reachable init (C.play w cs) := by
  induction cs generalizing w with
  | nil => exact h
  | cons c cs ih =>
    refine ih ?_
    cases k : C.try w c with
    | accepted w' r => exact .step h (C.call_iff.mp k)
    | rejected _ => exact h
    | fault _ => exact h

end Verum.Protocol
