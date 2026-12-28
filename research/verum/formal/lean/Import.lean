import Lean.Data.Json
import Verum

/-!
# From the syntax tree of the production parser to Verum Core

`verum-interp syntax FILE` writes the tree that the parser of `reachc` made,
constructor by constructor, and gives it no meaning. This file gives it one.
So no program has to be written again by hand in the syntax of the model.

Everything that decides what a program means is here, and is written from the
language reference: what a number says, what an operator is, that a call is the
body of the function, and that what follows a `check` depends on it. The
interpreter decides the same things in Haskell. If the two differ, the recorded
cases show it.

What is not known is refused, and never skipped. This is a program and not a
proof: a mistake here is one of the model, as a wrong transcription was.
-/

namespace Verum.Import

open Lean (Json)

abbrev Read := Except String

/-- A function of the program, with the type that it declares. -/
abbrev Functions := List (String × Fn)

/-- The one key of an object, and its value: how each constructor is written. -/
def node (j : Json) : Read (String × Json) := do
  match (← j.getObj?).toList with
  | [("unsupported", what)] =>
    .error s!"line {(what.getObjValD "line").compress}: the model has not {← (← what.getObjVal? "what").getStr?}"
  | [kv] => .ok kv
  | _ => .error s!"not a node of a syntax tree: {j.compress}"

def digits (base : Nat) (cs : List Char) : Read Nat := do
  if cs.isEmpty then .error "a number without digits"
  cs.foldlM (init := 0) fun n c => do
    let d := if c.isDigit then c.toNat - '0'.toNat
      else if 'a' ≤ c ∧ c ≤ 'f' then c.toNat - 'a'.toNat + 10
      else if 'A' ≤ c ∧ c ≤ 'F' then c.toNat - 'A'.toNat + 10 else base
    if d < base then .ok (base * n + d) else .error s!"not a digit: {c}"

/-- A number as it is written: decimal or hexadecimal, with `_` anywhere. -/
def number (s : String) : Read Word := do
  let n ← match s.toList.filter (· ≠ '_') with
    | '0' :: 'x' :: cs | '0' :: 'X' :: cs => digits 16 cs
    | cs => digits 10 cs
  if n ≤ uintMax then .ok (.ofNat 256 n) else .error s!"larger than UInt.max: {s}"

def typeOf (j : Json) : Read Ty := do
  match ← node j with
  | ("name", .str "UInt") => .ok .uint
  | ("name", .str "Bool") => .ok .bool
  | ("unit", _) => .ok .unit
  | _ => .error s!"the model has not the type {j.compress}"

def binary (op : String) (a b : Expr) : Read Expr :=
  match op with
  | "+" => .ok (.arith .add a b)
  | "-" => .ok (.arith .sub a b)
  | "*" => .ok (.arith .mul a b)
  | "/" => .ok (.arith .div a b)
  | "%" => .ok (.arith .mod a b)
  | "<" => .ok (.cmp .lt a b)
  | "<=" => .ok (.cmp .le a b)
  | ">" => .ok (.cmp .gt a b)
  | ">=" => .ok (.cmp .ge a b)
  | "==" => .ok (.eq a b)
  | "!=" => .ok (.ne a b)
  | "&&" => .ok (.and a b)
  | "||" => .ok (.or a b)
  | _ => .error s!"unknown operator: {op}"

/-- `assert(c)`, `check(c)` or `enforce(c)`, perhaps with a message. -/
def claim (j : Json) : Read (Option (Json × (Expr → Expr → Expr))) := do
  let ("call", .arr #[f, .arr args]) ← node j | return none
  let ("name", .str f) ← node f | return none
  let some make := [("assert", Expr.assertE), ("check", .checkE), ("enforce", .checkE)].lookup f
    | return none
  match args.toList with
  | [c] => return some (c, make)
  | [c, m] =>
    let ("string", _) ← node m | .error s!"the message of `{f}` is not a string"
    return some (c, make)
  | _ => .error s!"`{f}` with {args.size} arguments"

mutual

partial def exprOf (fs : Functions) (j : Json) : Read Expr := do
  match ← node j with
  | ("name", .str x) => .ok (.var x)
  | ("number", .str n) => return .uint (← number n)
  | ("bool", .bool b) => .ok (.bool b)
  | ("unit", _) => .ok .unit
  | ("binary", .arr #[.str op, a, b]) => binary op (← exprOf fs a) (← exprOf fs b)
  | ("not", a) => return .not (← exprOf fs a)
  | ("if", .arr #[c, t, e]) => return .ite (← exprOf fs c) (← blockOf fs t) (← blockOf fs e)
  | ("member", .arr #[a, .str "max"]) =>
    match ← node a with
    | ("name", .str "UInt") => .ok (.uint (.ofNat 256 uintMax))
    | _ => .error s!"the model has not `.max` of {a.compress}"
  | ("call", .arr #[f, .arr args]) =>
    let ("name", .str f) ← node f | .error s!"the model has not a call of {f.compress}"
    let some g := fs.lookup f | .error s!"the model has not the function `{f}`"
    if args.size ≠ g.params.length then .error s!"`{f}` with {args.size} arguments"
    return g.call (← args.toList.mapM (exprOf fs))
  | _ => .error s!"the model has not {j.compress}"

/-- A block has the value of its last item. -/
partial def blockOf (fs : Functions) (j : Json) : Read Expr := do
  let rec go : List Json → Read Expr
    | [] => .error "a block without a value"
    | [last] => do
      match ← node last with
      | ("expr", e) =>
        if (← claim e).isSome then .error "a block that ends with a claim"
        exprOf fs e
      | ("if", .arr #[c, t, e]) => return .ite (← exprOf fs c) (← blockOf fs t) (← blockOf fs e)
      | _ => .error "a block without a value"
    | i :: rest => do binds fs i (← go rest)
  go (← j.getArr?).toList

/-- An item that something follows. -/
partial def binds (fs : Functions) (i : Json) (rest : Expr) : Read Expr := do
  match ← node i with
  | ("let", .arr #[.str x, e]) => return .letE x (← exprOf fs e) rest
  | ("expr", e) =>
    let some (c, make) ← claim e | .error "a value that is not used"
    return make (← exprOf fs c) rest
  | _ => .error s!"the model has not {i.compress}"

end

/-- What a function of an API answers. Its body ends with `k(e)`, and in a
`reduce` with `next ()` after that. -/
def answerOf (fs : Functions) (k : String) (j : Json) : Read Expr := do
  let items := (← j.getArr?).toList
  let items ← match ← (items.getLast?.map node).getD (.error "an empty body") with
    | ("next", s) =>
      let ("unit", _) ← node s | .error "the model has no state here"
      .ok items.dropLast
    | _ => .ok items
  let some answer := items.getLast? | .error "a body without an answer"
  let ("expr", c) ← node answer | .error "the last step is not the answer"
  let ("call", .arr #[f, .arr #[e]]) ← node c | .error "the last step is not the answer"
  let ("name", .str f) ← node f | .error "the last step is not the answer"
  if f ≠ k then .error s!"`{f}` is called, and not `{k}`"
  items.dropLast.foldrM (binds fs) (← exprOf fs e)

/-- A `checking` block has claims only, so that it binds no names. -/
def checkingOf (fs : Functions) (rest : Expr) (j : Json) : Read Expr := do
  (← j.getArr?).toList.foldrM (init := rest) fun i rest => do
    let ("expr", e) ← node i | .error "the model has only claims in `checking`"
    let some (c, make) ← claim e | .error "the model has only claims in `checking`"
    return make (← exprOf fs c) rest

/-- One line of `verum-interp syntax`, after those before it. -/
def functionOf (fs : Functions) (j : Json) : Read (String × Fn) := do
  let name ← (← j.getObjVal? "name").getStr?
  match ← (← j.getObjVal? "kind").getStr? with
  | "fn" =>
    let params ← (← (← j.getObjVal? "params").getArr?).toList.mapM fun p => do
      let .arr #[.str x, t] := p | .error "not a parameter"
      return (x, ← typeOf t)
    let body ← match ← node (← j.getObjVal? "body") with
      | ("expr", e) => exprOf fs e
      | ("block", b) => blockOf fs b
      | _ => .error "not a body"
    return (name, ⟨params, ← typeOf (← j.getObjVal? "result"), body⟩)
  | "api" =>
    let ("fun", .arr #[.arr types, result]) ← node (← j.getObjVal? "type")
      | .error "not the type of a function"
    let names ← (← (← j.getObjVal? "names").getArr?).toList.mapM Json.getStr?
    if names.length ≠ types.size then .error "names and types that do not fit"
    if (← j.getObjVal? "others") != .arr #[] then
      .error s!"the model has not these clauses: {(← j.getObjVal? "others").compress}"
    let body ← answerOf fs (← (← j.getObjVal? "continuation").getStr?) (← j.getObjVal? "body")
    let body ← match ← j.getObjVal? "checking" with
      | .null => .ok body
      | b => checkingOf fs body b
    return (name, ⟨names.zip (← types.toList.mapM typeOf), ← typeOf result, body⟩)
  | k => .error s!"unknown kind of function: {k}"

/-- All functions of a program. Each must have the type that it declares: the
model judges that itself, and `reachc` has accepted the types too. -/
def program (lines : List Json) : Read Functions :=
  lines.foldlM (init := []) fun fs j => do
    let name := (j.getObjValD "name").compress
    let (x, f) ← (functionOf fs j).mapError fun e => s!"{name}: {e}"
    if (fs.lookup x).isSome then .error s!"two functions are called {x}"
    if ¬ f.check then .error s!"{name}: it has not the type that it declares"
    if ¬ f.body.supported then .error s!"{name}: the research compiler does not support it"
    return fs ++ [(x, f)]

/-- Whether two functions are written the same. -/
def same (f g : Fn) : Bool :=
  let text (f : Fn) := toString (repr (f.params, f.result)) ++ toString (repr f.body)
  text f == text g

end Verum.Import
