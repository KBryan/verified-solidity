# Feature: Lean 4 formal semantics for Verum

## Feature Description
A Lean 4 project in `research/verum/formal/lean/` that defines a small core of Verum mathematically, and proves properties of it that Lean's kernel checks.
It has an executable evaluator, an independent inductive semantics, a typing relation, a restricted compiler to a stack machine with a proof that it preserves meaning, and models of two protocols.
Its results are compared with the Haskell reference interpreter through recorded traces.

It is research: `reachc` does not use it, and it does not make the production compiler verified.

## User Story
As a researcher or auditor of Verum
I want a machine-checked meaning for a core of the language
So that a claim about the language or its compilation can be checked by a small kernel, and not only by tests

## Problem Statement
`research/verum/compiler-correctness.md` says that Verum "has no formal semantics of its own: its meaning is the Reach program it lowers to", and that semantic preservation is "tested only".
The first open question of `research/verum/assurance/README.md` is whether a small core can have a formal semantics and a lowering proved to preserve it.

## Solution Statement
Define the core, prove its metatheory, and prove a real translation correct, with the assumptions written down.
The central modelling decision follows the implementation:

- an arithmetic failure, or a false `assert`, is a **verification obligation**. `reachc` refuses the program, and the emitted Solidity computes in `unchecked` blocks. It is not a run-time failure;
- a false `check` is a **run-time refusal**, which reverts.

So the restricted compiler has two modes.
`guarded` emits a run-time guard for each obligation, with the formulas of `safeAdd`, `safeSub`, `safeMul` and `safeDiv` in `hs/sol/stdlib_reach.sol`.
`erased` emits none, as `reachc --sol` does, and is correct only where the obligations hold.

## Relevant Files
- `hs/src/Reach/Verum/Syntax.hs`, `Lower.hs`: the constructs and how they are lowered.
- `hs/sol/stdlib_reach.sol`: checked and unchecked arithmetic on the EVM.
- `hs/app/verum-interp/`: the reference interpreter, and the trace format `verum-trace/1`.
- `examples/verum/{02-calculator,04-inventory,12-agent-coordination,merchant-treasury}/index.verum`: what is modelled.
- `research/verum/assurance/`: the evidence that this adds to.
- `.github/workflows/ci.yml`: conventions for CI. It is not changed.

### New Files
- `research/verum/formal/lean/`: `lean-toolchain`, `lakefile.lean`, `lake-manifest.json`, `Verum.lean`, `Verum/**`, `Tests/**`, `Fixtures/**`, `README.md`
- `research/verum/formal/{README,proof-matrix,trusted-computing-base,open-obligations}.md`
- `specs/verum-core-semantics.md`
- `scripts/check-verum-lean.sh`, `.github/workflows/verum-lean.yml`

## Contract
**Risk**: R1. No file of the compiler, its runtime or its CI changes. The worst consequence is a false claim of assurance, so the wording and the integrity checks matter most.

**Invariants**:
- Nothing under `hs/`, `js/` or `examples/` changes, and compiling a Verum program never needs Lean.
- No theorem depends on `sorryAx`, a custom axiom, or `Lean.ofReduceBool` (`native_decide`).
- The target's semantics never mentions the source's, and the inductive semantics never mentions the evaluator.
- No document says that the production compiler is verified.

**Refusals**:
- The restricted compiler returns nothing for a construct it does not support.
- The fixture runner fails on an unknown format version, an unknown action, and an empty file. Something that was not compared is never counted as agreement.

**Failure behaviour**: an unfinished proof fails the build. The obligation goes to `open-obligations.md`.

**Simpler alternative rejected**: more differential tests. They show differences and never their absence, which is the gap here. Mathlib was considered and is not needed.

## Implementation Plan
### Phase 1: Foundation
The Lake project, words and checked arithmetic, syntax, types, values.
### Phase 2: Core Implementation
Evaluator, inductive semantics, metatheory, data types, the target machine, the compiler and its proof, then the protocol models.
### Phase 3: Integration
Traces from the reference interpreter, integrity checks, CI and documents.

## Step by Step Tasks
### 1. Establish the project with a pinned toolchain
### 2. Define words, failures and checked arithmetic, and prove their correctness
### 3. Define the core syntax, types, values, evaluator and inductive semantics
### 4. Prove correspondence, determinism, type soundness and the properties of bindings, conditionals and matches
### 5. Define the stack machine and the restricted compiler, and prove preservation in both modes
### 6. Model protocol execution, the merchant treasury and the coordination example, and prove their safety
### 7. Replay traces of the reference interpreter
### 8. Add the integrity checks, the script and the workflow
### 9. Write the documents
### 10. Run the `Validation Commands`

## Testing Strategy
### Unit Tests
`#guard` tests of the evaluator, the type checker, the compiler and the machine.
### Integration Tests
Recorded traces of `verum-interp`, for the calculator, the inventory, the treasury and the coordination example.
### Negative Cases
- An unfinished proof, a custom axiom and `native_decide` in a scratch module are each noticed by the integrity check.
- A trace with a changed answer, balance, status or category is noticed by the fixture runner.
- Erased code differs from the source where an obligation fails, so the hypothesis of its theorem is needed.
### Edge Cases
0, 1 and `UInt.max`; division by zero; an untaken branch that would fail; the block of the deadline and the one before.

## Acceptance Criteria
1. `lake build` succeeds from a clean checkout, with warnings as errors.
2. The toolchain is pinned to one version, and there are no dependencies.
3. Arithmetic failures have categories, and success is proved to agree with arithmetic on natural numbers.
4. Determinism, type preservation, progress and the correspondence of evaluator and relation are accepted by the kernel.
5. `compile` translates to a machine with untyped words and jumps, and its preservation theorem covers success and failure.
6. The treasury invariant is proved for every reachable state, and the safety properties of the coordination example hold.
7. The integrity check finds no forbidden axiom in any declaration.
8. Every recorded trace agrees, and altered ones are noticed.
9. `git diff --stat origin/main` shows no change under `hs/`, `js/` or `examples/`.
10. The proof matrix, the trusted base and the open obligations exist and agree with the code.

## Validation Commands
- `cd research/verum/formal/lean && lake build`
- `scripts/check-verum-lean.sh`
- `git diff --stat origin/main -- hs js examples .github/workflows/ci.yml` prints nothing
- `make sh-lint`

## Work Breakdown
**Complexity**: L. Ten steps, a new subsystem, no migration; one risk area, documentation and research.
**Recommended tickets**: 6
**Project**: Verum formal semantics

| # | Title | Type | Scope | Domain | Priority | Depends On | AC |
|---|---|---|---|---|---|---|---|
| 1 | Establish the Lean project and checked arithmetic | feature | Steps 1-2: a project that builds, with arithmetic theorems | agentic | 1 | — | 1, 2, 3 |
| 2 | Define Verum Core and prove its metatheory | feature | Steps 3-4 | agentic | 1 | 1 | 4 |
| 3 | Prove a restricted compiler correct | feature | Step 5 | agentic | 1 | 2 | 5 |
| 4 | Prove the treasury and coordination models safe | feature | Step 6 | agentic | 2 | 1 | 6 |
| 5 | Replay reference interpreter traces, and check proof integrity in CI | feature | Steps 7-8 | ci-cd | 2 | 2, 4 | 7, 8, 9 |
| 6 | Document scope, assumptions and open obligations | chore | Step 9 | docs | 2 | 3, 5 | 10 |

## Notes
Milestone 8 of [the assurance programme](verum-compiler-assurance.md).
The semantics itself is in [verum-core-semantics.md](verum-core-semantics.md).
