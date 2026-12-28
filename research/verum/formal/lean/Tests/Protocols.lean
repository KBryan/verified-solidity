import Verum

/-!
# Tests of the two protocols

They test above all what the reference interpreter leaves out: recipients that
refuse a payment, and callers that cannot pay.
-/

namespace Verum.Tests

open Protocol

def willing : Recipients := fun _ _ => true
def except (a : Address) : Recipients := fun b _ => b ≠ a

def why {S R : Type} : Outcome S R → Option Reason
  | .rejected r => some r
  | _ => none

/-- Calls one after the other; how each ended, and the world after them. -/
def play {S A R : Type} (C : Contract S A R) (w : World S) :
    List (Recipients × A × Msg) → List (Option Reason) × World S
  | [] => ([], w)
  | (env, a, m) :: cs =>
    let o := C.call env w a m
    let (rs, w') := play C (o.after w) cs
    ((match o with | .accepted _ _ => none | _ => some ((why o).getD .state)) :: rs, w')

/-! ## Treasury: 1 is the merchant, and each account has 100 -/

def shop : World Treasury.State := ⟨⟨1, 0⟩, ⟨0, fun _ => 100⟩⟩

def pay (who n : Nat) : Recipients × Treasury.Action × Msg := (willing, .pay (.ofNat 256 n), ⟨who, n, 0⟩)
def spend (env : Recipients) (who n : Nat) : Recipients × Treasury.Action × Msg :=
  (env, .spend (.ofNat 256 n), ⟨who, 0, 0⟩)

def shopping := play Treasury.contract shop
  [ pay 2 30, pay 3 101, pay 3 20, spend willing 2 10, spend willing 1 51, spend (except 1) 1 10
  , spend willing 1 15, (willing, .pay 5, ⟨2, 4, 0⟩) ]

#guard shopping.1 == [none, some .funds, none, some .caller, some .check, some .recipient, none, some .payment]
#guard shopping.2.state.treasury.toNat == 35
#guard shopping.2.ledger.held == 35
#guard [1, 2, 3].map shopping.2.ledger.accounts == [115, 70, 80]
#guard shopping.2.ledger.total [1, 2, 3] == 300
-- The treasury never passes `UInt.max`: such a payment is refused, and is not an overflow.
#guard why (Treasury.contract.call willing ⟨⟨1, .ofNat 256 uintMax⟩, ⟨uintMax, fun _ => 100⟩⟩
  (.pay 1) ⟨2, 1, 0⟩) == some .check

/-! ## Coordination: 1 proposes, 2 and 3 work, the share is 10, the deadline 100 -/

def job : World Coordination.State :=
  ⟨⟨1, 2, 3, 10, 100, .proposed, false, false⟩, ⟨20, fun _ => 0⟩⟩

def act (who : Nat) (a : Coordination.Action) (time : Nat := 0) (env := willing) :
    Recipients × Coordination.Action × Msg := (env, a, ⟨who, 0, time⟩)

def story (cs : List (Recipients × Coordination.Action × Msg)) :=
  let (rs, w) := play Coordination.contract job cs
  (rs, w.state.phase, w.ledger.held, [1, 2, 3].map w.ledger.accounts)

-- Both accept, and somebody else executes. Then it is over.
#guard story [act 9 .execute, act 2 .accept, act 2 .accept, act 9 .accept, act 9 .execute, act 3 .accept,
    act 1 .cancel, act 9 .execute 99, act 9 .execute]
  == ([some .check, none, none, some .caller, some .check, none, some .check, none, some .state],
    .executed, 0, [0, 10, 10])
-- Only the proposer cancels.
#guard story [act 2 .accept, act 2 .cancel, act 1 .cancel, act 3 .accept]
  == ([none, some .caller, none, some .state], .cancelled, 0, [20, 0, 0])
-- From the deadline on, the proposer gets it back, also if everybody accepted.
#guard story [act 2 .accept, act 3 .accept, act 1 .expire 99, act 9 .execute 100, act 2 .expire 100, act 1 .expire 100]
  == ([none, none, some .time, some .time, some .caller, none], .cancelled, 0, [20, 0, 0])
-- If the second worker refuses, the first one is not paid either.
#guard story [act 2 .accept, act 3 .accept, act 9 .execute 0 (except 3)]
  == ([none, none, some .recipient], .ready, 20, [0, 0, 0])

/-! ## Histories: the theorems of `Lifetime` have instances -/

def attempts {A : Type} (cs : List (Recipients × A × Msg)) : List (Attempt A) :=
  cs.map fun (env, a, m) => ⟨env, a, m⟩

example : Treasury.Init shop := ⟨rfl, rfl⟩
example : Coordination.Init job := ⟨rfl, rfl, rfl, by decide, by decide, rfl⟩

-- 30 and 20 come in, 15 goes out, and five calls are refused.
def shopped := attempts
  [ pay 2 30, pay 3 101, pay 3 20, spend willing 2 10, spend willing 1 51, spend (except 1) 1 10
  , spend willing 1 15, (willing, .pay 5, ⟨2, 4, 0⟩) ]

#guard Treasury.contract.paidIn shop shopped == 50
#guard Treasury.contract.payments shop shopped == [(1, 15)]
#guard (Treasury.contract.play shop shopped).state.treasury.toNat == 35

-- The second worker refuses once. Nobody is paid twice, or after the end.
def worked := attempts
  [act 2 .accept, act 3 .accept, act 9 .execute 0 (except 3), act 9 .execute, act 9 .execute, act 1 .expire 100]

#guard Coordination.contract.payments job (worked.take 3) == []
#guard Coordination.contract.payments job worked == [(2, 10), (3, 10)]

end Verum.Tests
