import Verum.Core.UInt256

/-!
# The syntax of Verum Core

The correspondence of each construct with a constructor of
`Reach.Verum.Syntax` is in `specs/verum-core-semantics.md`.

Names are strings, as in the source. There are no indices: the compiler to the
stack machine has to resolve names, which is part of what is proved of it.
-/

namespace Verum

abbrev Name := String

/-- Types. A record and a data type are lists of fields and of constructors,
in the order of their declaration. A constructor without a payload has a
payload of type `unit`. There are no recursive types, as in Verum. -/
inductive Ty where
  | uint
  | bool
  | unit
  | record (fields : List (Name × Ty))
  | data (ctors : List (Name × Ty))
  deriving Repr, Inhabited

abbrev Ctx := List (Name × Ty)

/-- Patterns. `C { f: p }` is `ctor C (record ...)`, and `C` alone is
`ctor C wild`. A record pattern may leave fields out. -/
inductive Pat where
  | wild
  | bind (x : Name)
  | uint (n : Word)
  | bool (b : Bool)
  | ctor (c : Name) (p : Pat)
  | record (ps : List (Name × Pat))
  deriving Repr, Inhabited

mutual

inductive Expr where
  | uint (n : Word)
  | bool (b : Bool)
  | unit
  | var (x : Name)
  | arith (op : ArithOp) (a b : Expr)
  | cmp (op : CmpOp) (a b : Expr)
  | eq (a b : Expr)
  | not (a : Expr)
  | and (a b : Expr)
  | or (a b : Expr)
  | ite (c t e : Expr)
  /-- `let x = e`, and what follows it. -/
  | letE (x : Name) (e body : Expr)
  /-- `assert(c)`, and what follows it. -/
  | assertE (c body : Expr)
  /-- `check(c)` or `enforce(c)`, and what follows it. -/
  | checkE (c body : Expr)
  /-- A call of a function whose parameters are the names in `args`, and whose
  body mentions nothing else. Verum has no recursion, so every call can be
  written with the body in place, as Reach does when it evaluates one. -/
  | call (args : Fields) (body : Expr)
  | record (fs : Fields)
  | proj (e : Expr) (f : Name)
  /-- A constructor `c` of the data type with constructors `cs`. -/
  | ctor (cs : List (Name × Ty)) (c : Name) (e : Expr)
  | matchE (e : Expr) (arms : Arms)
  deriving Repr

inductive Fields where
  | nil
  | cons (x : Name) (e : Expr) (rest : Fields)
  deriving Repr

/-- `p if guard => body`. An arm without a guard has the guard `true`. -/
inductive Arms where
  | nil
  | cons (p : Pat) (guard body : Expr) (rest : Arms)
  deriving Repr

end

instance : Inhabited Expr := ⟨.unit⟩

/-- `a != b`. The lowering writes the same test as for `==`, negated. -/
def Expr.ne (a b : Expr) : Expr := .not (.eq a b)

/-- A function: its parameters with their types, its result and its body. -/
structure Fn where
  params : Ctx
  result : Ty
  body : Expr

/-- `f(a, b)`: the arguments are evaluated from left to right. -/
def Fn.call (f : Fn) (args : List Expr) : Expr :=
  .call ((f.params.zip args).foldr (fun (p, e) r => .cons p.1 e r) .nil) f.body

def Fields.ofList : List (Name × Expr) → Fields
  | [] => .nil
  | (x, e) :: r => .cons x e (.ofList r)

def Arms.ofList : List (Pat × Expr × Expr) → Arms
  | [] => .nil
  | (p, g, b) :: r => .cons p g b (.ofList r)

end Verum
