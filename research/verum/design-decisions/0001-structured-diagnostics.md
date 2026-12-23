# 1. Structured diagnostics

Date: 2026-12-22.
Status: implemented; awaiting human review of the changes under `hs/src/Reach/Verify/` and `hs/src/Reach/Verum/`.

## Context

An agent or editor had to read the compiler's text to learn why a program was rejected.
The text is written for people, repeats itself between modes, and says "timed out" whenever the solver gives up.

## Decision

`reachc --diagnostics FILE` writes one JSON document for each run.

- **Same facts, second form.**
  Diagnostics are recorded where the text is printed, from the same trace, so the two cannot disagree about the result.
  The printed text and existing error formats do not change.
- **Evidence is kept apart from advice.**
  `obligation` and `counterexample` come from the solver, and are `null` when it gave none.
  `suggestion` is fixed text for a category.
- **Uncertainty is not failure.**
  `status` separates `failed`, `timeout` and `unknown`, and `outcome` separates a wrong program from a broken installation or compiler.
- **Unknown is `null`, not a guess.**
  Lowering keeps Verum's lines and not its columns, so later errors have no column.
- **It is written for every outcome**, and an old file is deleted first, so a reader cannot take an earlier success for this run's.

Diagnostics are collected in a global variable.
The verifier reports from many places that do not share an environment, and `reachc` compiles one program per process.

## Two changes to behaviour

- A Verum program can no longer be compiled with verification disabled.
  Before, `reachc` with the environment variable for disabling verification emitted unverified Solidity from a `.verum` file and exited with status 0.
- A failed refinement now says which one, as in ``refinement on `n` ``.
  This needed a message in the lowered program, which changes the output of two golden tests.

Neither changes which claims are made or proved.

## Alternatives

- **Parse the text**: breaks whenever the wording changes.
- **Extend `--verify-report`**: it only describes programs that reach verification, and other tools read it.
- **A language server**: useful later, and can be built on this document.
