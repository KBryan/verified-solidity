import Verum.Proofs.Determinism
import Verum.Proofs.TypeSafety
import Verum.Proofs.TypeChecker

/-!
# `examples/verum/04-inventory`

```verum
type Item = | Empty | Potion { doses: UInt } | Sword { damage: UInt }
type Used = { left: Item, points: UInt }
```
-/

namespace Verum.Inventory

def item : Ctx :=
  [("Empty", .unit), ("Potion", .record [("doses", .uint)]), ("Sword", .record [("damage", .uint)])]

def used : Ctx := [("left", .data item), ("points", .uint)]

def empty : Expr := .ctor item "Empty" .unit
def potion (e : Expr) : Expr := .ctor item "Potion" (.record (.ofList [("doses", e)]))
def sword (e : Expr) : Expr := .ctor item "Sword" (.record (.ofList [("damage", e)]))

def result (left points : Expr) : Expr := .record (.ofList [("left", left), ("points", points)])

/-- `fn use(item: Item) -> Used = match item { ... }` -/
def use : Fn :=
  ⟨[("item", .data item)], .record used,
    .matchE (.var "item") (.ofList
      [ (.ctor "Empty" .wild, .bool true, result empty (.uint 0))
      , (.ctor "Potion" (.record [("doses", .bind "doses")]), .bool true,
          .ite (.cmp .gt (.var "doses") (.uint 1))
            (result (potion (.arith .sub (.var "doses") (.uint 1))) (.uint 10))
            (.ite (.eq (.var "doses") (.uint 1))
              (result empty (.uint 10))
              (result empty (.uint 0))))
      , (.ctor "Sword" (.record [("damage", .bind "damage")]), .bool true,
          result (.var "item") (.var "damage")) ])⟩

/-- The match of `rejected-missing-case.verum`, which has no arm for `Sword`. -/
def missingCase : Expr :=
  .matchE (.var "item") (.ofList
    [ (.ctor "Empty" .wild, .bool true, .uint 0)
    , (.ctor "Potion" (.record [("doses", .bind "doses")]), .bool true, .var "doses") ])

theorem use_typed : use.WellTyped := Fn.check_sound (by decide)

/-- A match with a missing case has no type. -/
theorem missingCase_untyped (τ : Ty) : ¬ HasTy [("item", .data item)] missingCase τ := by
  intro h
  cases h with
  | matchE he hc _ =>
    cases he with
    | var hx =>
      simp only [List.lookup_cons_self, Option.some.injEq] at hx
      subst hx
      exact absurd hc (by decide)

/-- The values of the type `Item` are the three kinds of item. -/
theorem item_cases {v : Value} (h : HasV v (.data item)) :
    v = .data "Empty" .unit ∨
    (∃ n, v = .data "Potion" (.record [("doses", .uint n)])) ∨
    (∃ n, v = .data "Sword" (.record [("damage", .uint n)])) := by
  have one : ∀ {x : Name} {w : Value}, HasV w (.record [(x, .uint)]) →
      ∃ n, w = .record [(x, .uint n)] := by
    intro x w h
    cases h with
    | record h => cases h with
      | cons hv h => cases hv; cases h; exact ⟨_, rfl⟩
  cases h with
  | data hc hv =>
    simp only [item, List.lookup] at hc
    split at hc
    · rename_i e; cases hc; cases hv; rw [eq_of_beq e]; exact .inl rfl
    · split at hc
      · rename_i e; cases hc
        obtain ⟨n, rfl⟩ := one hv
        rw [eq_of_beq e]; exact .inr (.inl ⟨n, rfl⟩)
      · split at hc
        · rename_i e; cases hc
          obtain ⟨n, rfl⟩ := one hv
          rw [eq_of_beq e]; exact .inr (.inr ⟨n, rfl⟩)
        · cases hc

/-- **Using any item succeeds**, and gives a value of the declared type: every
kind of item has an arm, and `doses - 1` cannot underflow where it is. -/
theorem use_total {v : Value} (h : HasV v (.data item)) :
    ∃ r, Eval [("item", v)] use.body (.ok r) ∧ HasV r (.record used) := by
  have hρ : Conforms [("item", v)] use.params := .cons h .nil
  rcases progress use_typed.2 hρ with h | ⟨f, hf⟩
  · exact h
  · exfalso
    have hf := eval_complete hf
    rcases item_cases h with rfl | ⟨n, rfl⟩ | ⟨n, rfl⟩
    · simp [use, eval, evalArms, evalFields, Arms.ofList, Fields.ofList, result, empty,
        Pat.matches, List.lookup] at hf
    · by_cases h1 : 1 < n.toNat
      · obtain ⟨z, hz, _⟩ := checkedSub_ok (x := n) (y := 1#256) (Nat.le_of_lt h1)
        simp [use, eval, evalArms, evalFields, Arms.ofList, Fields.ofList, result, potion,
          Pat.matches, Pat.matchesAll, List.lookup, CmpOp.eval, ArithOp.eval, h1, hz] at hf
      · by_cases h2 : n = 1#256
        · subst h2
          simp [use, eval, evalArms, evalFields, Arms.ofList, Fields.ofList, result, empty,
            Pat.matches, Pat.matchesAll, List.lookup, CmpOp.eval, Value.equal] at hf
        · simp [use, eval, evalArms, evalFields, Arms.ofList, Fields.ofList, result, empty,
            Pat.matches, Pat.matchesAll, List.lookup, CmpOp.eval, Value.equal, h1, h2] at hf
    · simp [use, eval, evalArms, evalFields, Arms.ofList, Fields.ofList, result,
        Pat.matches, Pat.matchesAll, List.lookup] at hf

end Verum.Inventory
