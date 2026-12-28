import Lean.Elab.Command
import Lean.Util.CollectAxioms
import Verum

/-!
# What the proofs rest on

`#audit Verum` fails unless every declaration of every module of `Verum` uses
no axiom but three standard ones of Lean, and is neither unsafe nor partial.
`sorry` is an axiom (`sorryAx`), and `native_decide` adds one.
`scripts/check-verum-lean.sh` tests that it finds each of these.

Then the principal theorems, with their axioms. `#guard_msgs` fails if the
record is wrong.
-/

namespace Audit

open Lean Elab Command

def standard : List Name := [``propext, ``Classical.choice, ``Quot.sound]

/-- Checks the modules whose name starts with `root`, and the file itself. -/
elab "#audit " root:ident : command => do
  let env ← getEnv
  let mut count := 0
  let mut theorems := 0
  let mut bad : Array MessageData := #[]
  for (name, info) in env.constants.toList do
    let here := match env.getModuleIdxFor? name with
      | some i => root.getId.isPrefixOf env.header.moduleNames[i.toNat]!
      | none => true
    unless here do continue
    count := count + 1
    if info matches .thmInfo _ then theorems := theorems + 1
    -- Lean makes these to run a definition, and no proof can use them.
    let compiled := name matches .str _ "_unsafe_rec" | .str _ "_impl"
    if (info.isUnsafe ∨ info.isPartial) ∧ ¬ compiled then
      bad := bad.push m!"{name} is unsafe or partial"
    -- `partial` hides a definition behind one of these. `deriving Repr` does it too.
    let printer := name.components.any fun c => c.toString.startsWith "instRepr"
    if info matches .opaqueInfo _ then
      unless printer do bad := bad.push m!"{name} is opaque"
    if info matches .axiomInfo _ then bad := bad.push m!"{name} is an axiom"
    for a in ← liftCoreM (collectAxioms name) do
      unless standard.contains a do bad := bad.push m!"{name} uses {a}"
  if theorems = 0 then throwError "nothing to audit in {root.getId}"
  unless bad.isEmpty do throwError MessageData.joinSep bad.toList "\n"
  -- Not an information message of the build: it is one line of the report.
  IO.println s!"audit: {count} declarations of {root.getId}, {theorems} of them theorems, use standard axioms only"

#audit Verum

/-- info: 'Verum.arith_iff' depends on axioms: [propext, Classical.choice, Quot.sound] -/
#guard_msgs in #print axioms Verum.arith_iff

/-- info: 'Verum.arith_unique' depends on axioms: [propext, Classical.choice, Quot.sound] -/
#guard_msgs in #print axioms Verum.arith_unique

/-- info: 'Verum.arith_in_range' depends on axioms: [propext, Classical.choice, Quot.sound] -/
#guard_msgs in #print axioms Verum.arith_in_range

/-- info: 'Verum.arith_failure_is_obligation' depends on axioms: [propext, Classical.choice, Quot.sound] -/
#guard_msgs in #print axioms Verum.arith_failure_is_obligation

/-- info: 'Verum.eval_iff' depends on axioms: [propext, Classical.choice, Quot.sound] -/
#guard_msgs in #print axioms Verum.eval_iff

/-- info: 'Verum.eval_deterministic' depends on axioms: [propext, Classical.choice, Quot.sound] -/
#guard_msgs in #print axioms Verum.eval_deterministic

/-- info: 'Verum.stuck_iff' depends on axioms: [propext, Classical.choice, Quot.sound] -/
#guard_msgs in #print axioms Verum.stuck_iff

/-- info: 'Verum.type_preservation' depends on axioms: [propext, Classical.choice, Quot.sound] -/
#guard_msgs in #print axioms Verum.type_preservation

/-- info: 'Verum.progress' depends on axioms: [propext, Classical.choice, Quot.sound] -/
#guard_msgs in #print axioms Verum.progress

/-- info: 'Verum.infer_sound' depends on axioms: [propext, Classical.choice, Quot.sound] -/
#guard_msgs in #print axioms Verum.infer_sound

/-- info: 'Verum.infer_complete' depends on axioms: [propext, Classical.choice, Quot.sound] -/
#guard_msgs in #print axioms Verum.infer_complete

/-- info: 'Verum.infer_iff' depends on axioms: [propext, Classical.choice, Quot.sound] -/
#guard_msgs in #print axioms Verum.infer_iff

/-- info: 'Verum.type_unique' depends on axioms: [propext, Classical.choice, Quot.sound] -/
#guard_msgs in #print axioms Verum.type_unique

/-- info: 'Verum.Fn.check_iff' depends on axioms: [propext, Classical.choice, Quot.sound] -/
#guard_msgs in #print axioms Verum.Fn.check_iff

/-- info: 'Verum.cover_selects' depends on axioms: [propext, Classical.choice, Quot.sound] -/
#guard_msgs in #print axioms Verum.cover_selects

/-- info: 'Verum.match_progress' depends on axioms: [propext, Classical.choice, Quot.sound] -/
#guard_msgs in #print axioms Verum.match_progress

/-- info: 'Verum.eval_shadow' depends on axioms: [propext, Classical.choice, Quot.sound] -/
#guard_msgs in #print axioms Verum.eval_shadow

/-- info: 'Verum.eval_unused_binding' depends on axioms: [propext, Classical.choice, Quot.sound] -/
#guard_msgs in #print axioms Verum.eval_unused_binding

/-- info: 'Verum.ite_ignores_untaken' depends on axioms: [propext, Classical.choice, Quot.sound] -/
#guard_msgs in #print axioms Verum.ite_ignores_untaken

/-- info: 'Verum.assert_erasable' depends on axioms: [propext, Classical.choice, Quot.sound] -/
#guard_msgs in #print axioms Verum.assert_erasable

/-- info: 'Verum.compile_correct' depends on axioms: [propext, Classical.choice, Quot.sound] -/
#guard_msgs in #print axioms Verum.compile_correct

/-- info: 'Verum.compile_erased_correct' depends on axioms: [propext, Classical.choice, Quot.sound] -/
#guard_msgs in #print axioms Verum.compile_erased_correct

/-- info: 'Verum.compile_reflects' depends on axioms: [propext, Classical.choice, Quot.sound] -/
#guard_msgs in #print axioms Verum.compile_reflects

/-- info: 'Verum.compile_total' depends on axioms: [propext, Classical.choice, Quot.sound] -/
#guard_msgs in #print axioms Verum.compile_total

/-- info: 'Verum.Fn.check_correct' depends on axioms: [propext, Classical.choice, Quot.sound] -/
#guard_msgs in #print axioms Verum.Fn.check_correct

/-- info: 'Verum.verified_erasure' depends on axioms: [propext, Classical.choice, Quot.sound] -/
#guard_msgs in #print axioms Verum.verified_erasure

/-- info: 'Verum.erasure_needs_verification' depends on axioms: [propext, Classical.choice, Quot.sound] -/
#guard_msgs in #print axioms Verum.erasure_needs_verification

/-- info: 'Verum.Calculator.average_correct' depends on axioms: [propext, Classical.choice, Quot.sound] -/
#guard_msgs in #print axioms Verum.Calculator.average_correct

/-- info: 'Verum.Calculator.average_verified' depends on axioms: [propext, Classical.choice, Quot.sound] -/
#guard_msgs in #print axioms Verum.Calculator.average_verified

/-- info: 'Verum.Calculator.average_machine' depends on axioms: [propext, Classical.choice, Quot.sound] -/
#guard_msgs in #print axioms Verum.Calculator.average_machine

/-- info: 'Verum.Calculator.badAverage_not_verified' depends on axioms: [propext, Classical.choice, Quot.sound] -/
#guard_msgs in #print axioms Verum.Calculator.badAverage_not_verified

/-- info: 'Verum.Inventory.use_total' depends on axioms: [propext, Classical.choice, Quot.sound] -/
#guard_msgs in #print axioms Verum.Inventory.use_total

/-- info: 'Verum.Inventory.missingCase_untyped' depends on axioms: [propext, Classical.choice, Quot.sound] -/
#guard_msgs in #print axioms Verum.Inventory.missingCase_untyped

/-- info: 'Verum.Protocol.Contract.call_iff' depends on axioms: [propext, Classical.choice, Quot.sound] -/
#guard_msgs in #print axioms Verum.Protocol.Contract.call_iff

/-- info: 'Verum.Protocol.Contract.step_deterministic' depends on axioms: [propext, Classical.choice, Quot.sound] -/
#guard_msgs in #print axioms Verum.Protocol.Contract.step_deterministic

/-- info: 'Verum.Protocol.Contract.rejected_preserves' depends on axioms: [propext, Classical.choice] -/
#guard_msgs in #print axioms Verum.Protocol.Contract.rejected_preserves

/-- info: 'Verum.Protocol.Contract.terminal_no_step' does not depend on any axioms -/
#guard_msgs in #print axioms Verum.Protocol.Contract.terminal_no_step

/-- info: 'Verum.Protocol.Contract.Step.conserves' depends on axioms: [propext, Classical.choice, Quot.sound] -/
#guard_msgs in #print axioms Verum.Protocol.Contract.Step.conserves

/-- info: 'Verum.Treasury.init_invariant' depends on axioms: [propext] -/
#guard_msgs in #print axioms Verum.Treasury.init_invariant

/-- info: 'Verum.Treasury.deposit_preserves' depends on axioms: [propext, Classical.choice, Quot.sound] -/
#guard_msgs in #print axioms Verum.Treasury.deposit_preserves

/-- info: 'Verum.Treasury.withdrawal_preserves' depends on axioms: [propext, Classical.choice, Quot.sound] -/
#guard_msgs in #print axioms Verum.Treasury.withdrawal_preserves

/-- info: 'Verum.Treasury.treasury_invariant_preserved' depends on axioms: [propext, Classical.choice, Quot.sound] -/
#guard_msgs in #print axioms Verum.Treasury.treasury_invariant_preserved

/-- info: 'Verum.Treasury.withdrawal_authority' depends on axioms: [propext, Classical.choice, Quot.sound] -/
#guard_msgs in #print axioms Verum.Treasury.withdrawal_authority

/-- info: 'Verum.Treasury.spend_effect' depends on axioms: [propext, Classical.choice, Quot.sound] -/
#guard_msgs in #print axioms Verum.Treasury.spend_effect

/-- info: 'Verum.Treasury.no_fault' depends on axioms: [propext, Classical.choice, Quot.sound] -/
#guard_msgs in #print axioms Verum.Treasury.no_fault

/-- info: 'Verum.Treasury.merchant_can_empty' depends on axioms: [propext, Classical.choice, Quot.sound] -/
#guard_msgs in #print axioms Verum.Treasury.merchant_can_empty

/-- info: 'Verum.Coordination.ready_accepted' depends on axioms: [propext, Classical.choice, Quot.sound] -/
#guard_msgs in #print axioms Verum.Coordination.ready_accepted

/-- info: 'Verum.Coordination.executed_accepted' depends on axioms: [propext, Classical.choice, Quot.sound] -/
#guard_msgs in #print axioms Verum.Coordination.executed_accepted

/-- info: 'Verum.Coordination.execution_needs_ready' depends on axioms: [propext, Classical.choice, Quot.sound] -/
#guard_msgs in #print axioms Verum.Coordination.execution_needs_ready

/-- info: 'Verum.Coordination.terminal_no_step' depends on axioms: [propext, Classical.choice, Quot.sound] -/
#guard_msgs in #print axioms Verum.Coordination.terminal_no_step

/-- info: 'Verum.Coordination.reward_accounting' depends on axioms: [propext, Classical.choice, Quot.sound] -/
#guard_msgs in #print axioms Verum.Coordination.reward_accounting

/-- info: 'Verum.Coordination.execution_pays' depends on axioms: [propext, Classical.choice, Quot.sound] -/
#guard_msgs in #print axioms Verum.Coordination.execution_pays

/-- info: 'Verum.Coordination.no_fault' depends on axioms: [propext, Classical.choice, Quot.sound] -/
#guard_msgs in #print axioms Verum.Coordination.no_fault

/-- info: 'Verum.Coordination.no_liveness' depends on axioms: [propext, Classical.choice, Quot.sound] -/
#guard_msgs in #print axioms Verum.Coordination.no_liveness

/-- info: 'Verum.Protocol.Contract.play_skip' depends on axioms: [propext, Classical.choice] -/
#guard_msgs in #print axioms Verum.Protocol.Contract.play_skip

/-- info: 'Verum.Protocol.Contract.play_accounting' depends on axioms: [propext, Classical.choice, Quot.sound] -/
#guard_msgs in #print axioms Verum.Protocol.Contract.play_accounting

/-- info: 'Verum.Protocol.Contract.Reachable.play' depends on axioms: [propext, Classical.choice, Quot.sound] -/
#guard_msgs in #print axioms Verum.Protocol.Contract.Reachable.play

/-- info: 'Verum.Treasury.lifetime_accounting' depends on axioms: [propext, Classical.choice, Quot.sound] -/
#guard_msgs in #print axioms Verum.Treasury.lifetime_accounting

/-- info: 'Verum.Coordination.reward_paid_once' depends on axioms: [propext, Classical.choice, Quot.sound] -/
#guard_msgs in #print axioms Verum.Coordination.reward_paid_once

end Audit
