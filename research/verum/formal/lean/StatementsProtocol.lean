import Verum.Examples.Treasury
import Verum.Examples.Coordination

/-!
# What the theorems about whole histories say

As `Statements.lean`, for `Verum/Protocol/History.lean` and
`Verum/Examples/Lifetime.lean`: `lake comparator --config
comparator-protocol.json` checks that the theorems there say this. It is a file
of its own because the two contracts use lemmas that `Statements.lean` states.

What a history is, what is paid in and what is paid out are written out here
again. What a step is (`Protocol/Transitions`), and the two contracts, are
imported: a change there is not noticed here. The fixtures are the check for
these.
-/

namespace Verum

/-! ## Histories of a contract: any calls, accepted or not -/

namespace Protocol

variable {S A R : Type}

structure Attempt (A : Type) where
  env : Recipients
  action : A
  msg : Msg

def Contract.try (C : Contract S A R) (w : World S) (c : Attempt A) : Outcome S R :=
  C.call c.env w c.action c.msg

def Outcome.receipt? : Outcome S R → Option (Receipt R)
  | .accepted _ r => some r
  | _ => none

def Contract.play (C : Contract S A R) (w : World S) : List (Attempt A) → World S
  | [] => w
  | c :: cs => C.play ((C.try w c).after w) cs

def Contract.paidIn (C : Contract S A R) (w : World S) : List (Attempt A) → Nat
  | [] => 0
  | c :: cs => (match (C.try w c).receipt? with | some _ => c.msg.value | none => 0) +
      C.paidIn ((C.try w c).after w) cs

def Contract.payments (C : Contract S A R) (w : World S) : List (Attempt A) → Transfers
  | [] => []
  | c :: cs => (match (C.try w c).receipt? with | some r => r.transfers | none => []) ++
      C.payments ((C.try w c).after w) cs

/-- A call that is not accepted can be left out, wherever it is. -/
theorem Contract.play_skip {C : Contract S A R} {w : World S} {xs ys : List (Attempt A)}
    {c : Attempt A} (h : (C.try (C.play w xs) c).receipt? = none) :
    C.play w (xs ++ c :: ys) = C.play w (xs ++ ys) ∧
      C.payments w (xs ++ c :: ys) = C.payments w (xs ++ ys) := sorry

/-- What is held is what was held, with what came in and without what went out. -/
theorem Contract.play_accounting (C : Contract S A R) (w : World S) (cs : List (Attempt A)) :
    (C.play w cs).ledger.held + (C.payments w cs).total = w.ledger.held + C.paidIn w cs := sorry

end Protocol

open Protocol

/-- No history gets more out of the treasury than was paid in, and it all goes
to the merchant. -/
theorem Treasury.lifetime_accounting {w : World Treasury.State} (h : Treasury.Init w)
    (cs : List (Attempt Treasury.Action)) :
    (Treasury.contract.payments w cs).total +
        (Treasury.contract.play w cs).state.treasury.toNat = Treasury.contract.paidIn w cs ∧
      ∀ t ∈ Treasury.contract.payments w cs, t.1 = w.state.merchant := sorry

/-- The reward leaves once. -/
theorem Coordination.reward_paid_once {w : World Coordination.State} (h : Coordination.Init w)
    (cs : List (Attempt Coordination.Action)) :
    (Coordination.contract.payments w cs).total =
      if (Coordination.contract.play w cs).state.phase.isOpen then 0
      else 2 * w.state.share.toNat := sorry

end Verum
