import Verum.Core.Syntax

/-!
# Values, environments and their types
-/

namespace Verum

inductive Value where
  | uint (n : Word)
  | bool (b : Bool)
  | unit
  | record (fields : List (Name × Value))
  | data (c : Name) (payload : Value)
  deriving Repr, Inhabited

/-- The latest binding is the first. An environment is never changed: `let`
makes a longer one. -/
abbrev Env := List (Name × Value)

mutual

/-- `v` is a value of type `τ`. -/
inductive HasV : Value → Ty → Prop where
  | uint (n : Word) : HasV (.uint n) .uint
  | bool (b : Bool) : HasV (.bool b) .bool
  | unit : HasV .unit .unit
  | record {vs : Env} {r : Ctx} : HasVs vs r → HasV (.record vs) (.record r)
  | data {c : Name} {v : Value} {cs : Ctx} {τ : Ty} :
      cs.lookup c = some τ → HasV v τ → HasV (.data c v) (.data cs)

/-- The same names in the same order, with values of their types. It is what
makes a record have its type, and an environment conform to a context. -/
inductive HasVs : Env → Ctx → Prop where
  | nil : HasVs [] []
  | cons {x : Name} {v : Value} {τ : Ty} {vs : Env} {r : Ctx} :
      HasV v τ → HasVs vs r → HasVs ((x, v) :: vs) ((x, τ) :: r)

end

/-- `ρ` conforms to `Γ`. -/
abbrev Conforms (ρ : Env) (Γ : Ctx) : Prop := HasVs ρ Γ

/-! ## Patterns -/

mutual

/-- What a pattern binds in a value, or `none` if it does not match. -/
def Pat.matches : Pat → Value → Option Env
  | .wild, _ => some []
  | .bind x, v => some [(x, v)]
  | .uint n, .uint m => if n = m then some [] else none
  | .bool a, .bool b => if a = b then some [] else none
  | .ctor c p, .data c' v => if c = c' then p.matches v else none
  | .record ps, .record vs => Pat.matchesAll ps vs
  | _, _ => none

def Pat.matchesAll : List (Name × Pat) → Env → Option Env
  | [], _ => some []
  | (f, p) :: ps, vs =>
    match vs.lookup f with
    | none => none
    | some v =>
      match p.matches v with
      | none => none
      | some δ =>
        match Pat.matchesAll ps vs with
        | none => none
        | some δ' => some (δ ++ δ')

end

mutual

/-- The types of what a pattern binds, if it is a pattern for values of `τ`. -/
def Pat.types : Pat → Ty → Option Ctx
  | .wild, _ => some []
  | .bind x, τ => some [(x, τ)]
  | .uint _, .uint => some []
  | .bool _, .bool => some []
  | .ctor c p, .data cs =>
    match cs.lookup c with
    | none => none
    | some τ => p.types τ
  | .record ps, .record r => Pat.typesAll ps r
  | _, _ => none

def Pat.typesAll : List (Name × Pat) → Ctx → Option Ctx
  | [], _ => some []
  | (f, p) :: ps, r =>
    match r.lookup f with
    | none => none
    | some τ =>
      match p.types τ with
      | none => none
      | some Δ =>
        match Pat.typesAll ps r with
        | none => none
        | some Δ' => some (Δ ++ Δ')

end

mutual

/-- It matches every value of its type. -/
def Pat.total : Pat → Bool
  | .wild | .bind _ => true
  | .record ps => Pat.totalAll ps
  | _ => false

def Pat.totalAll : List (Name × Pat) → Bool
  | [] => true
  | (_, p) :: ps => p.total && Pat.totalAll ps

end

/-- Some arm without a guard has a pattern that satisfies `q`. -/
def Arms.any (q : Pat → Bool) : Arms → Bool
  | .nil => false
  | .cons p (.bool true) _ rest => q p || rest.any q
  | .cons _ _ _ rest => rest.any q

def Pat.totalFor (c : Name) : Pat → Bool
  | .ctor c' p => c == c' && p.total
  | _ => false

/-- A test that some arm is chosen for every value of `τ`. It accepts a last
arm that catches everything, one arm for each constructor, and both Booleans.
`reachc` accepts more: it also combines nested patterns. -/
def Arms.cover (arms : Arms) (τ : Ty) : Bool :=
  arms.any Pat.total ||
  match τ with
  | .data cs => cs.all fun (c, _) => arms.any (Pat.totalFor c)
  | .bool =>
    arms.any (fun | .bool true => true | _ => false) &&
    arms.any (fun | .bool false => true | _ => false)
  | _ => false

end Verum
