/-!
# Money: what the contract holds, and what each account has

Amounts are natural numbers here. That a contract never holds more than
`UInt.max` is an assumption of the verifier about ether, and is not used.
-/

namespace Verum.Protocol

abbrev Address := Nat

structure Ledger where
  /-- What the contract holds: `balance()`. -/
  held : Nat
  accounts : Address → Nat

/-- Money that is to be sent, and to whom. -/
abbrev Transfers := List (Address × Nat)

def Transfers.total (ts : Transfers) : Nat := (ts.map Prod.snd).sum

/-- **Whether each account takes each payment.** An account can be a contract
that refuses, so this is part of the environment, and not assumed. -/
abbrev Recipients := Address → Nat → Bool

def Ledger.receive (l : Ledger) (a : Address) (n : Nat) : Ledger :=
  ⟨l.held + n, fun b => if b = a then l.accounts b - n else l.accounts b⟩

def Ledger.send (l : Ledger) (a : Address) (n : Nat) : Ledger :=
  ⟨l.held - n, fun b => if b = a then l.accounts b + n else l.accounts b⟩

/-- All of the payments are made, in order. -/
inductive Pays (env : Recipients) : Transfers → Ledger → Ledger → Prop where
  | nil {l : Ledger} : Pays env [] l l
  | cons {a : Address} {n : Nat} {ts : Transfers} {l l' : Ledger} :
      n ≤ l.held → env a n = true → Pays env ts (l.send a n) l' → Pays env ((a, n) :: ts) l l'

inductive PayError where
  /-- More than the contract holds. The verifier proves that this cannot be. -/
  | overdraft
  /-- The recipient did not take it. -/
  | refused
  deriving Repr, DecidableEq

def payAll (env : Recipients) : Transfers → Ledger → Except PayError Ledger
  | [], l => .ok l
  | (a, n) :: ts, l =>
    if n ≤ l.held then
      if env a n = true then payAll env ts (l.send a n) else .error .refused
    else .error .overdraft

theorem payAll_iff {env : Recipients} {ts : Transfers} {l l' : Ledger} :
    payAll env ts l = .ok l' ↔ Pays env ts l l' := by
  constructor
  · intro h
    induction ts generalizing l with
    | nil => cases h; exact .nil
    | cons t ts ih =>
      obtain ⟨a, n⟩ := t
      unfold payAll at h
      split at h
      · split at h
        · exact .cons ‹_› ‹_› (ih h)
        · cases h
      · cases h
  · intro h
    induction h with
    | nil => rfl
    | cons hn ha _ ih => simp [payAll, hn, ha, ih]

theorem Pays.held {env : Recipients} {ts : Transfers} {l l' : Ledger} (h : Pays env ts l l') :
    l'.held + ts.total = l.held := by
  induction h with
  | nil => rfl
  | cons hn _ _ ih =>
    simp only [Transfers.total, List.map_cons, List.sum_cons, Ledger.send] at ih ⊢
    omega

/-! ## Conservation -/

/-- What some accounts and the contract have together. -/
def Ledger.total (l : Ledger) (who : List Address) : Nat :=
  l.held + (who.map l.accounts).sum

theorem sum_other {f g : Address → Nat} {a : Address} {who : List Address} (h : a ∉ who)
    (e : ∀ b, b ≠ a → g b = f b) : (who.map g).sum = (who.map f).sum := by
  congr 1
  exact List.map_congr_left fun b m => e b fun k => h (k ▸ m)

/-- Changing one account changes the sum by as much. -/
theorem sum_update {f g : Address → Nat} {a : Address} {who : List Address} (hn : who.Nodup)
    (h : a ∈ who) (e : ∀ b, b ≠ a → g b = f b) :
    (who.map g).sum + f a = (who.map f).sum + g a := by
  induction who with
  | nil => cases h
  | cons b who ih =>
    simp only [List.nodup_cons] at hn
    simp only [List.map_cons, List.sum_cons]
    by_cases k : b = a
    · subst k
      have := sum_other hn.1 e
      omega
    · have := ih hn.2 ((List.mem_cons.mp h).resolve_left fun x => k x.symm)
      have := e b k
      omega

theorem Ledger.receive_total {l : Ledger} {a : Address} {n : Nat} {who : List Address}
    (hn : who.Nodup) (h : a ∈ who) (hp : n ≤ l.accounts a) :
    (l.receive a n).total who = l.total who := by
  have := sum_update (f := l.accounts) (g := (l.receive a n).accounts) hn h
    (fun b k => by simp [Ledger.receive, k])
  simp only [Ledger.receive, Ledger.total, _root_.ite_true] at this ⊢
  omega

theorem Pays.total {env : Recipients} {ts : Transfers} {l l' : Ledger} {who : List Address}
    (h : Pays env ts l l') (hn : who.Nodup) (hw : ∀ t ∈ ts, t.1 ∈ who) :
    l'.total who = l.total who := by
  induction h with
  | nil => rfl
  | @cons a n ts l l' hl _ _ ih =>
    rw [ih fun t m => hw t (List.mem_cons_of_mem _ m)]
    have := sum_update (f := l.accounts) (g := (l.send a n).accounts) hn
      (hw _ List.mem_cons_self) (fun b k => by simp [Ledger.send, k])
    simp only [Ledger.send, Ledger.total, _root_.ite_true] at this ⊢
    omega

end Verum.Protocol
