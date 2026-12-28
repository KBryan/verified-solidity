# The reference interpreter

`hs/app/verum-interp` runs a Verum program from its syntax tree, and says what each call must do.
It is an executable reading of the language, for testing the compiler.
It is not part of `reachc`, and what it says is not a proof.

[The first spec](../../../specs/verum-reference-interpreter.md) explains why it exists: a lowering in which `delete` did nothing passed every other check.

## Independence

It imports `Reach.Verum.Lexer`, `Reach.Verum.Parser` and `Reach.Verum.Syntax`, and nothing else of the compiler.
A unit test reads its imports and fails if that changes.
It does not use the lowering, Reach's evaluator, the verifier, the code generators, or emitted Solidity.

It is written in Haskell because the parser is.
In another language it would need a second parser, with mistakes of its own, or a dump of the syntax tree, which is one more thing to trust.

What it still shares with the compiler:

| Shared | A mistake that nobody would see |
|---|---|
| The lexer and parser | A program that both misread in the same way, such as a wrong precedence |
| The author's reading of the documentation | A rule that the documents leave open, decided the same way twice |
| The mapping from a call to its Solidity signature, in `scripts/verum-differential.py` | None known: a wrong one makes calls fail, which is a disagreement |

The hand-written contracts in `examples/verum/foundry-test/test/Reference.sol` do not share the parser, so they stay.

## Meaning of expressions

- **Order**: operands, arguments and fields are evaluated from left to right. Evaluation has no effects, so the order shows only in which failure is reported first.
- **`UInt`**: a whole number from 0 to 2^256 - 1. `+`, `-`, `*`, `/` and `%` give the exact result.
- **Arithmetic failure**: a result out of range, or a division by zero, is not a refused call. The verifier claims it cannot happen, so it is reported as a *false claim*.
- **`and`, `or`, `if`, `match`**: only what is needed is evaluated.
- **Bindings**: a name is bound once. There is no assignment to it.
- **`match`**: the first arm whose pattern fits and whose guard holds. Its bindings exist only in that arm.
- **`assert`, a refinement, `invariant`**: if it does not hold, a false claim.
- **`check`, `enforce`**: if it does not hold, the call is refused.
  In an invariant it is a false claim instead: the contract does not have the invariant, so the verifier must prove the check.

## Meaning of a protocol

- The first `publishes` deploys the contract.
- The program waits for one or more *steps*. A call to any other is refused.
- **Participants** are bound to the first account that takes one of their steps. After that only this account can.
- **`api` functions** can be called by whom `by` and `allowing` say.
- **Payments** must be exactly the amount that the program names. A token must have been approved.
- **A time limit `d`** is a block number. The step is possible before block `d`, and what follows the limit from block `d` on.
- **`closeTo(P, f)`** pays all that is held to P and ends the program. Any participant may call it, and anyone while a participant is not yet known.
- **A refused call changes nothing**: not the state, balances, events or views.
- **When the program ends**, nothing may be left. That is a claim, so it is checked. After that every call is refused and views cannot be read.
- Time and accounts are simulated: block numbers never go back, and there are five fixed accounts.

## Four ways to stop

| Result | Meaning |
|---|---|
| `Refused`, with one of `state`, `time`, `caller`, `check`, `payment`, `commitment` | the contract must refuse the call too |
| `FalseClaim` | something that the verifier proves is false: a bug in the verifier, or here |
| `Unsupported` | the interpreter does not support the construct; it stops, with its line and name |
| `Broken` | the calls make no sense, such as paying more ether than exists |

## What it does not support

It refuses each of these by name, before the first call or when it is reached:

`pays`; `each`; `import`; `interface`; an included interface other than `hasRandom`; a block of steps after a time limit; a time limit on `fork`; a limit other than `absoluteTime`; a case of `reduce` or `fork` in which a participant publishes; arrays; `digest`; more than one token; a map whose keys are not addresses; two steps on one line; a file without exactly one protocol.

It skips one claim and says so: `unknowable` is about what can be known, and not about what happens.
The report lists it under `notEvaluated`.

## Use

```bash
verum-interp generate SEED SEQUENCES CALLS program.verum   # choose calls, and write a trace of each sequence
verum-interp run program.verum < traces.jsonl              # make the calls of recorded traces again
verum-interp syntax program.verum                          # write each function as the parser read it; runs nothing
```

Exit codes: 0; 1, wrong use; 2, broken; 3, unsupported; 4, a false claim; 5, a function was never accepted.

A trace is one line of JSON.
Each step has the action, caller, payment, time, arguments, state before and after, status, category and reason of a refusal, returned value, transfers, balance changes, events, and whether the program has ended.

Tests: `hs/test/Reach/Test_VerumInterp.hs`, 19 of them.
