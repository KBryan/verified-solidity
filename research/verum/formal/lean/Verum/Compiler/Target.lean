import Verum.Core.UInt256

/-!
# The target: a stack machine

It is specified without the source language: this file imports only the type of
a word. It is like the EVM where that matters here:

* a stack of 256-bit words, and no types. `true` is a word like any other;
* `add`, `sub` and `mul` wrap;
* `div` and `mod` by zero give 0;
* the first operand of an operation is on top of the stack;
* control flow is by jumps.

It is simpler than the EVM in that a jump goes forward by a number of
instructions, code cannot jump back, `slide` is one instruction and not
several `SWAP` and `POP`, and there is no gas, memory, storage or limit on the
stack.
-/

namespace Verum.Target

inductive Instr where
  | push (w : Word)
  /-- Copy the word at depth `n`; `dup 0` copies the top. -/
  | dup (n : Nat)
  | pop
  | swap
  /-- Drop the `n` words below the top. -/
  | slide (n : Nat)
  | add | sub | mul | div | mod
  | lt | eq | isZero
  /-- Skip `n` instructions. -/
  | jump (n : Nat)
  /-- Take the top, and skip `n` instructions if it is zero. -/
  | jumpIfZero (n : Nat)
  /-- Undo everything, with a code that says why. -/
  | revert (code : Word)
  deriving Repr, DecidableEq

abbrev Code := List Instr
abbrev Stack := List Word

/-- Ways to stop without a stack. -/
inductive Halt where
  /-- There was too little on the stack. -/
  | underflow
  | revert (code : Word)
  deriving Repr, DecidableEq

def ofBool (b : Bool) : Word := if b then 1 else 0

/-- An operation on the two words on top. The first one is the top. -/
def Instr.binary : Instr → Option (Word → Word → Word)
  | .add => some (· + ·)
  | .sub => some (· - ·)
  | .mul => some (· * ·)
  | .div => some fun x y => if y = 0 then 0 else x / y
  | .mod => some fun x y => if y = 0 then 0 else x % y
  | .lt => some fun x y => ofBool (decide (x.toNat < y.toNat))
  | .eq => some fun x y => ofBool (decide (x = y))
  | _ => none

/-- Run code, after skipping some instructions of it. Running off the end
stops, and gives the stack. -/
def exec : Code → Nat → Stack → Except Halt Stack
  | [], _, s => .ok s
  | _ :: c, n + 1, s => exec c n s
  | .push w :: c, 0, s => exec c 0 (w :: s)
  | .dup n :: c, 0, s =>
    match s[n]? with
    | some w => exec c 0 (w :: s)
    | none => .error .underflow
  | .pop :: c, 0, _ :: s => exec c 0 s
  | .swap :: c, 0, x :: y :: s => exec c 0 (y :: x :: s)
  | .slide n :: c, 0, x :: s => exec c 0 (x :: s.drop n)
  | .isZero :: c, 0, x :: s => exec c 0 (ofBool (decide (x = 0)) :: s)
  | .jump n :: c, 0, s => exec c n s
  | .jumpIfZero n :: c, 0, x :: s => if x = 0 then exec c n s else exec c 0 s
  | .revert w :: _, 0, _ => .error (.revert w)
  | i :: c, 0, x :: y :: s =>
    match i.binary with
    | some f => exec c 0 (f x y :: s)
    | none => .error .underflow
  | _ :: _, 0, _ => .error .underflow

def run (c : Code) (s : Stack) : Except Halt Stack := exec c 0 s

end Verum.Target
