import Lean.Data.Json
import Import

/-!
# Replays fixtures on the model

    lake exe verum-fixtures FILE...

Each file has a header, and then one case on each line; README.md documents
the format. The expected results were recorded from the Haskell reference
interpreter, which shares no code with this model.

Exit codes: 0, every case agrees; 1, a case does not; 2, a file that cannot be
replayed, so that nothing is known of it.
-/

open Lean (Json)
open Verum Verum.Protocol

abbrev Read := Except String

def formatName : String := "verum-conformance/1"
def semantics : String := "verum-core/1"

/-! ## Reading and writing values -/

def natOf (j : Json) : Read Nat := do
  let s ← j.getStr?
  match s.toNat? with
  | some n => .ok n
  | none => .error s!"not a number: {s}"

def intOf (j : Json) : Read Int := do
  let s ← j.getStr?
  match s.toInt? with
  | some n => .ok n
  | none => .error s!"not a number: {s}"

def addressOf (j : Json) : Read Address := do
  let s ← j.getStr?
  let digits := (s.toList.drop 2).map fun c =>
    if c.isDigit then some (c.toNat - '0'.toNat)
    else if 'a' ≤ c ∧ c ≤ 'f' then some (c.toNat - 'a'.toNat + 10) else none
  if s.toList.take 2 ≠ ['0', 'x'] ∨ digits.length ≠ 40 ∨ digits.any Option.isNone then
    .error s!"not an address: {s}"
  .ok (digits.foldl (fun n d => 16 * n + d.getD 0) 0)

def wordOf (j : Json) : Read Word := do
  let n ← natOf (← j.getObjVal? "UInt")
  if n ≤ uintMax then .ok (.ofNat 256 n) else .error s!"not a UInt: {n}"

def tag (k : String) (j : Json) : Json := Json.mkObj [(k, j)]
def uintJson (w : Word) : Json := tag "UInt" (toString w.toNat)
def boolJson (b : Bool) : Json := tag "Bool" b
def unitJson : Json := tag "Unit" .null
def addressJson (a : Address) : Json :=
  let d := String.ofList (Nat.toDigits 16 a)
  tag "Address" ("0x".pushn '0' (40 - d.length) ++ d)

mutual

def valueJson : Value → Json
  | .uint w => uintJson w
  | .bool b => boolJson b
  | .unit => unitJson
  | .record fs => tag "Record" (Json.mkObj (fieldsJson fs))
  | .data c .unit => tag "Data" (Json.mkObj [("constructor", c), ("payload", .null)])
  | .data c v => tag "Data" (Json.mkObj [("constructor", c), ("payload", valueJson v)])

def fieldsJson : Env → List (String × Json)
  | [] => []
  | (x, v) :: fs => (x, valueJson v) :: fieldsJson fs

end

def failureName : Failure → String
  | .overflow => "overflow"
  | .underflow => "underflow"
  | .divByZero => "divByZero"
  | .assertion => "assertion"
  | .check => "check"

def reasonName : Reason → String
  | .state => "state"
  | .time => "time"
  | .caller => "caller"
  | .check => "check"
  | .payment => "payment"
  | .funds => "funds"
  | .recipient => "recipient"

/-! ## Expressions

The functions are those that the production parser read: see `Import`. -/

def word : Value → Option Word
  | .uint w => some w
  | .bool b => some (Target.ofBool b)
  | _ => none

/-- The machine did what it had to do; a source that is stuck has no such thing. -/
def agrees (want : Option (Except Target.Halt Target.Stack)) :
    Except Target.Halt Target.Stack → Bool
  | .ok s => match want with
    | some (.ok s') => s == s'
    | _ => false
  | .error h => match want with
    | some (.error h') => h == h'
    | _ => false

/-- One case, on the evaluator and on both forms of the compiled code. That
the last two agree with the first is a theorem, `Fn.check_correct` and
`compile_erased_correct`, so there a difference would be one of running it. -/
def expressionCase (functions : Import.Functions) (j : Json) : Read (Option String) := do
  let name ← (← j.getObjVal? "function").getStr?
  let some f := functions.lookup name | .error s!"unknown function: {name}"
  let args ← (← (← j.getObjVal? "args").getArr?).toList.mapM wordOf
  if f.params.map (fun p => p.2.same .uint) ≠ args.map (fun _ => true) then
    .error s!"arguments that are not those of {name}"
  let want ← j.getObjVal? "expect"
  let some guarded := compile .guarded f.layout f.body | .error s!"not compiled: {name}"
  let some erased := compile .erased f.layout f.body | .error s!"not compiled: {name}"
  let stack := args.reverse
  let guarded := Target.run guarded stack
  let erased := Target.run erased stack
  let source := eval ((f.params.map Prod.fst).zip (args.map .uint)) f.body
  let (got, target, both) : Json × Option (Except Target.Halt Target.Stack) × Bool :=
    match source with
    | .ok v => (Json.mkObj [("value", valueJson v)], (word v).map fun w => .ok (w :: stack), true)
    | .error (.fail f) =>
      (Json.mkObj [("failure", failureName f)], some (.error (.revert f.code)), f.classify = .refusal)
    | .error .stuck => (Json.mkObj [("failure", "stuck")], none, false)
  if got != want then return some s!"{name}: expected {want.compress}, evaluated {got.compress}"
  if ¬ agrees target guarded then return some s!"{name}: the guarded code differs: {repr guarded}"
  if both ∧ ¬ agrees target erased then return some s!"{name}: the erased code differs: {repr erased}"
  return none

/-! ## Programs that were transcribed by hand

The theorems about a program are about a function of `Verum/Examples`. This
compares it with what the production parser reads in the program. -/

def transcribed : List (String × List (String × Fn)) :=
  [ ("examples/verum/02-calculator/index.verum",
      [ ("min", Calculator.min), ("max", Calculator.max), ("average", Calculator.average)
      , ("Calc_divide", Calculator.divide) ])
  , ("examples/verum/02-calculator/rejected-average.verum", [("average", Calculator.badAverage)]) ]

/-- One function that a theorem is about. -/
def transcriptionCase (program : String) (functions : Import.Functions) (j : Json) :
    Read (Option String) := do
  let name ← (← j.getObjVal? "function").getStr?
  let some f := (transcribed.lookup program).bind (·.lookup name)
    | .error s!"no theorem is about {name} of {program}"
  let some g := functions.lookup name | .error s!"unknown function: {name}"
  if Import.same f g then return none
  return some s!"{name}: the program has another function than the theorems: {repr g.body}"

/-! ## Protocols -/

/-- A call, as recorded. -/
structure Call where
  action : String
  args : List Json
  msg : Msg

/-- A contract of the model, and how the names of the program map to it. -/
structure Model where
  {S A R : Type}
  contract : Contract S A R
  /-- The first publication: the state, and what is held. -/
  start : Call → Read (S × Nat)
  action : Call → Read A
  answer : R → Json
  state : S → List (String × Json)

/-- A pure function. The programs are well typed, so it is never stuck. -/
def apply (f : Fn) (args : List Value) : Except Failure Value :=
  match eval (f.params.map Prod.fst |>.zip args) f.body with
  | .ok v => .ok v
  | .error (.fail f) => .error f
  | .error .stuck => .error .assertion

def startOf (name : String) (c : Call) : Read Address := do
  if c.action ≠ name ∨ c.args ≠ [] ∨ c.msg.value ≠ 0 then .error s!"not the first step: {c.action}"
  .ok c.msg.caller

def unknown {α : Type} (c : Call) : Read α := .error s!"unknown action: {c.action}"

/-- A contract that is never paid, pays nobody, and never ends. -/
def free {S A R : Type} (checks : S → A → Except Failure Unit)
    (body : S → A → Address → Except Failure (R × S)) : Contract S A R where
  terminal _ := false
  timely _ _ _ := true
  allows _ _ _ := true
  checks := checks
  price _ _ := 0
  body s x who := match body s x who with
    | .ok (r, s) => .ok ⟨[], r, s⟩
    | .error f => .error f

def calculator : Model where
  S := Address
  A := Bool × Word × Word
  R := Value
  contract := free
    (fun _ (divide, _, y) => if divide ∧ y = 0 then .error .check else .ok ())
    (fun s (divide, x, y) _ => do
      let f := if divide then Calculator.divide else Calculator.average
      return (← apply f [.uint x, .uint y], s))
  start c := do return (← startOf "Owner@23" c, 0)
  action c := match c.action, c.args with
    | "Calc_average", [x, y] => do return (false, ← wordOf x, ← wordOf y)
    | "Calc_divide", [x, y] => do return (true, ← wordOf x, ← wordOf y)
    | _, _ => unknown c
  answer := valueJson
  state s := [("Owner", addressJson s)]

inductive Player where
  | hold (v : Value)
  | use

def inventory : Model where
  S := Address × List (Address × Value)
  A := Player
  R := Value
  contract := free (fun _ _ => .ok ()) fun (game, items) x who => match x with
    | .hold v => .ok (.unit, game, (who, v) :: items.filter (·.1 ≠ who))
    | .use => do
      let used ← apply Inventory.use [(items.lookup who).getD (.data "Empty" .unit)]
      match used with
      | .record [("left", left), ("points", points)] =>
        .ok (points, game, (who, left) :: items.filter (·.1 ≠ who))
      | _ => .error .assertion
  start c := do return ((← startOf "Game@36" c, []), 0)
  action c := match c.action, c.args with
    | "Player_takePotion", [n] => do
      return .hold (.data "Potion" (.record [("doses", .uint (← wordOf n))]))
    | "Player_takeSword", [n] => do
      return .hold (.data "Sword" (.record [("damage", .uint (← wordOf n))]))
    | "Player_use", [] => .ok .use
    | _, _ => unknown c
  answer := valueJson
  state s := ("Game", addressJson s.1) ::
    s.2.map fun (who, v) => (s!"map 0, account {who}", valueJson v)

def treasury : Model where
  contract := Treasury.contract
  start c := do return (⟨← startOf "Merchant@11" c, 0⟩, 0)
  action c := match c.action, c.args with
    | "Customer_pay", [n] => do return .pay (← wordOf n)
    | "Owner_spend", [n] => do return .spend (← wordOf n)
    | _, _ => unknown c
  answer := uintJson
  state s := [("Merchant", addressJson s.merchant), ("treasury", uintJson s.treasury)]

def phaseName : Coordination.Phase → String
  | .proposed => "Proposed"
  | .ready => "Ready"
  | .executed => "Executed"
  | .cancelled => "Cancelled"

def coordination : Model where
  contract := Coordination.contract
  start c := match c.action, c.args with
    | "Proposer@27", [first, second, share, deadline] => do
      let first ← addressOf (← first.getObjVal? "Address")
      let second ← addressOf (← second.getObjVal? "Address")
      let share ← wordOf share
      -- The conditions of `Coordination.Init`
      if first = second ∨ 2 * share.toNat > uintMax ∨ c.msg.value ≠ 2 * share.toNat then
        .error "this proposal is not accepted"
      return (⟨c.msg.caller, first, second, share, ← wordOf deadline, .proposed, false, false⟩,
        c.msg.value)
    | _, _ => unknown c
  action c := match c.action, c.args with
    | "Worker_accept", [] => .ok .accept
    | "Agent_execute", [] => .ok .execute
    | "Agent_cancel", [] => .ok .cancel
    | "Proposer@64", [] => .ok .expire
    | _, _ => unknown c
  answer
    | .bool b => boolJson b
    | .unit => unitJson
  state s :=
    [ ("Proposer", addressJson s.proposer), ("first", addressJson s.first)
    , ("second", addressJson s.second), ("share", uintJson s.share)
    , ("deadline", uintJson s.deadline), ("one", boolJson s.one), ("two", boolJson s.two)
    , ("phase", valueJson (.data (phaseName s.phase) .unit)) ]

def models : List (String × Model) :=
  [ ("examples/verum/02-calculator/index.verum", calculator)
  , ("examples/verum/04-inventory/index.verum", inventory)
  , ("examples/verum/merchant-treasury/index.verum", treasury)
  , ("examples/verum/12-agent-coordination/index.verum", coordination) ]

def callOf (j : Json) : Read Call := do
  return ⟨← (← j.getObjVal? "action").getStr?, (← (← j.getObjVal? "args").getArr?).toList,
    ⟨← addressOf (← j.getObjVal? "caller"), ← natOf (← j.getObjVal? "payment"),
      ← (← j.getObjVal? "time").getNat?⟩⟩

/-- What each account starts with: the interpreter never runs out. -/
def plenty : Nat := 2 ^ 300

/-- Compares everything that the fixture says can be seen after a call. -/
def compareStep (m : Model) (accounts : List Address) (want : Json)
    (old new : World m.S) (result : List (String × Json)) : Read (Option String) := do
  let ended := m.contract.terminal new.state
  let changes := accounts.filterMap fun a =>
    let d : Int := (new.ledger.accounts a : Int) - old.ledger.accounts a
    if d = 0 then none else some (a, d)
  let want' ← (← want.getObjVal? "balanceChanges").getObj?
  let wanted ← want'.toList.mapM fun (k, v) => do return (← addressOf (.str k), ← intOf v)
  if ¬ (changes.all (wanted.contains ·) ∧ wanted.all (changes.contains ·)) then
    return some s!"expected the changes {repr wanted}, got {repr changes}"
  -- What the program held is gone when it ends.
  let state := if ended then [] else m.state new.state
  let got := result ++ [("state", Json.mkObj state), ("terminated", .bool ended)]
  let all ← want.getObj?
  if all.toList.length ≠ got.length + 1 then
    return some s!"expected {want.compress}, got {(Json.mkObj got).compress}"
  for (k, v) in got do
    match want.getObjVal? k with
    | .ok w => if w != v then return some s!"{k}: expected {w.compress}, got {v.compress}"
    | .error _ => return some s!"{k}: not expected, got {v.compress}"
  return none

def transferJson (t : Address × Nat) : Read Json := do
  return Json.mkObj [("to", ← (addressJson t.1).getObjVal? "Address"), ("amount", toString t.2)]

/-- Who refuses to be paid while this call runs: nobody, if it does not say. -/
def refusers (step : Json) : Read (List Address) :=
  match step.getObjVal? "refuses" with
  | .ok who => do (← who.getArr?).toList.mapM addressOf
  | .error _ => .ok []

/-- One sequence of calls. -/
def protocolCase (m : Model) (accounts : List Address) (j : Json) : Read (Option String) := do
  let steps := (← (← j.getObjVal? "steps").getArr?).toList
  let first :: steps := steps | .error "no steps"
  if ¬ (← refusers first).isEmpty then .error "the first step pays nobody who could refuse"
  let c ← callOf first
  let (s, held) ← m.start c
  let rich : World m.S := ⟨s, ⟨0, fun _ => plenty⟩⟩
  let mut w : World m.S := ⟨s, rich.ledger.receive c.msg.caller held⟩
  let accepted (r : Json) (ts : List Json) :=
    [("status", .str "accepted"), ("returns", r), ("transfers", .arr ts.toArray)]
  if let some e ← compareStep m accounts (← first.getObjVal? "expect") rich w (accepted unitJson []) then
    return some s!"step 0, {c.action}: {e}"
  let mut n := 0
  for step in steps do
    n := n + 1
    let c ← callOf step
    let refuses ← refusers step
    let o := m.contract.call (fun a _ => ¬ refuses.contains a) w (← m.action c) c.msg
    let result ← match o with
      | .accepted _ r =>
        (r.transfers.mapM transferJson).map fun ts => accepted (m.answer r.answer) ts
      | .rejected why => .ok [("status", .str "rejected"), ("category", .str (reasonName why))]
      | .fault why => .ok [("status", .str "fault"), ("category", .str (reprStr why))]
    if let some e ← compareStep m accounts (← step.getObjVal? "expect") w (o.after w) result then
      return some s!"step {n}, {c.action}: {e}"
    w := o.after w
  return none

/-! ## Files -/

/-- The functions of the program, as the production parser read them. -/
def syntaxOf (head : Json) : Read Import.Functions := do
  Import.program (← (← head.getObjVal? "syntax").getArr?).toList

/-- What replays a case of a file with this header. -/
def caseOf (kind program : String) (head : Json) : Read (Json → Read (Option String)) :=
  match kind with
  | "expression" => return expressionCase (← syntaxOf head)
  | "transcription" => do
    let some fs := transcribed.lookup program | .error s!"no theorem is about {program}"
    -- Each of them has a case, so that none is forgotten.
    let named ← (← (← head.getObjVal? "functions").getArr?).toList.mapM Json.getStr?
    if named ≠ fs.map Prod.fst then .error s!"theorems are about {fs.map Prod.fst}, and not {named}"
    return transcriptionCase program (← syntaxOf head)
  | "protocol" => do
    let some m := models.lookup program | .error s!"no model of {program}"
    let accounts ← (← (← head.getObjVal? "accounts").getArr?).toList.mapM addressOf
    return protocolCase m accounts
  | k => .error s!"unknown kind: {k}"

def replay (text : String) : Read (String × Nat × List String) := do
  let lines := (text.splitOn "\n").filter (· ≠ "")
  let head :: cases := lines | .error "empty"
  if cases.isEmpty then .error "no cases"
  let head ← Json.parse head
  let field (k : String) : Read String := do (← head.getObjVal? k).getStr?
  if (← field "format") ≠ formatName then .error s!"unknown format: {← field "format"}"
  if (← field "semantics") ≠ semantics then .error s!"other semantics: {← field "semantics"}"
  let program ← field "program"
  let one ← caseOf (← field "kind") program head
  let mut bad := []
  let mut n := 0
  for c in cases do
    n := n + 1
    match Json.parse c >>= one with
    | .ok none => pure ()
    | .ok (some e) => bad := s!"case {n}: {e}" :: bad
    | .error e => .error s!"case {n}: {e}"
  return (program, n, bad.reverse)

def main (files : List String) : IO UInt32 := do
  if files.isEmpty then
    IO.eprintln "usage: verum-fixtures FILE..."
    return 2
  let mut code := 0
  for f in files do
    match replay (← IO.FS.readFile f) with
    | .error e =>
      IO.eprintln s!"{f}: cannot be replayed: {e}"
      code := 2
    | .ok (program, n, bad) =>
      IO.println s!"{program}: {n - bad.length} of {n} cases agree"
      for e in bad.take 10 do IO.eprintln s!"{f}: {e}"
      if ¬ bad.isEmpty ∧ code = 0 then code := 1
  return code
