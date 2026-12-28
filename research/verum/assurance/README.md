# Compiler assurance

Status on 2026-12-28.

## Objective

Three things should behave the same: the Verum program that somebody writes, the program that the verifier reasons about, and the Solidity that runs on the EVM.
In other words, if the verifier proves a property of a program, the contract should have it.

**This is an aim, and not a theorem.**
Nothing here proves that the compiler preserves meaning.
What there is: tests that try to show that it does not, with a record of what they can and cannot find.

| Document | Answers |
|---|---|
| [baseline.md](baseline.md) | What was true before this work, and how fast and large is the output? |
| [reference-interpreter.md](reference-interpreter.md) | What does a Verum program mean, independently of the compiler? |
| [differential-testing.md](differential-testing.md) | Does the contract do that? What would this notice? |
| [regression-matrix.md](regression-matrix.md) | Which mistakes were made in the verifier, and do they stay corrected? |
| [../evidence/false-claims](../evidence/false-claims/README.md) | Does the verifier refuse false claims that nobody chose? |
| [reproducibility.md](reproducibility.md) | Does somebody else get the same result from a report? |
| [../compiler-correctness.md](../compiler-correctness.md) | What does "verified" rest on? |

## Architecture

```text
                       ┌─> reference interpreter ───────────────> what must happen ─┐
program ─> parser ─────┤                                                            ├─ compared
                       └─> lowering ─> Reach ─┬─> verifier ─> Z3 ─> proved or refused │
                                              └─> Solidity ─> solc ─> EVM ─> what does ┘
```

The two paths share the lexer and the parser, and nothing after them.
When the interpreter finds a claim false that the verifier proved, that is reported too, so the comparison also tests the verifier.

## Trusted base

If one of these is wrong, a "verified" contract can be wrong: the lexer, parser and lowering of Verum; Reach's evaluator, linearizer and optimizer; the encoding for Z3; Z3 and its cache; the Solidity generator; `solc`; the EVM.

This work makes none of them smaller.
It gives the lowering, the optimizer, the generator and, in part, the encoding an independent check, on 16 programs.
The interpreter and the scripts are not in the trusted base: a mistake in them hides a bug, or reports one that is not there, but does not change a contract.

## What is known, and how

- `PROVED`: by Z3, for each program, about the program after lowering.
- `ENFORCED`: the compiler refuses a program that does otherwise.
- `RUNTIME_CHECKED`: the contract checks it, and refuses the call.
- `DIFFERENTIALLY_TESTED`: random calls do the same on the interpreter and the contract.
- `TESTED`: by tests written for it.
- `ASSUMED`, `UNSUPPORTED`, `UNKNOWN`.

| Capability | Classification | Evidence | Limits |
|---|---|---|---|
| Arithmetic stays in range | PROVED, DIFFERENTIALLY_TESTED | [corrections](regression-matrix.md), `branch-range`, `mandatory-claims` | The sum of all payments is ASSUMED to fit |
| Pure expressions, records, data types, `match` | DIFFERENTIALLY_TESTED, TESTED | `02-calculator`, `04-inventory`, `operations` | Arrays are UNSUPPORTED by the interpreter |
| `match` covers every case | ENFORCED | `hs/t/n/verum_match_missing.verum` | |
| Names are immutable | ENFORCED | `hs/t/n/verum_shadow.verum`, `verum_var.verum` | |
| Assertions, refinements and invariants hold | PROVED, DIFFERENTIALLY_TESTED | the interpreter checks each one as it runs; [random false ones](../evidence/false-claims/README.md) are refused | Refinements are not among the random ones |
| A claim that is not decided is not proved | ENFORCED, TESTED | [corrections](regression-matrix.md), `solver-undecided` | A cached answer is ASSUMED to be right |
| Transfers are covered, and nothing is left at the end | PROVED, DIFFERENTIALLY_TESTED | `08-escrow`, `merchant-treasury` | Ether that is forced in is not counted |
| The right account is paid | DIFFERENTIALLY_TESTED, TESTED | transfers and balances of every call | Not PROVED unless the program states it. That the program names the right account is UNKNOWN to every tool |
| Only the stated callers can call | ENFORCED, PROVED, RUNTIME_CHECKED, DIFFERENTIALLY_TESTED | `caller-rules`, `who-may-call` | |
| Time limits | RUNTIME_CHECKED, DIFFERENTIALLY_TESTED | both sides of each deadline, 5 programs | Only `absoluteTime`; not on `fork` |
| A refused call changes nothing | RUNTIME_CHECKED, DIFFERENTIALLY_TESTED | balances, views, maps and events after each refusal | State that no view shows is not read |
| Tokens | DIFFERENTIALLY_TESTED, TESTED | `13-token-vault`, one token | Fees and rebasing are UNSUPPORTED, and nothing detects them |
| Commitments | RUNTIME_CHECKED, DIFFERENTIALLY_TESTED | `05-coin-toss`, `06-rock-paper-scissors` | The hash is ASSUMED to have no collisions |
| Secrecy (`unknowable`) | PROVED, TESTED | [corrections](regression-matrix.md), `unknowable`; [random false claims](../evidence/false-claims/README.md) are refused | The interpreter does not evaluate it. By a search in a graph, and not by Z3. A hash of a value that is easy to guess is accepted |
| Views and events | DIFFERENTIALLY_TESTED | `07-merchant-shop`, `13-token-vault` | |
| Money can be withdrawn | UNKNOWN, with a warning for some cases | [`RW0007`](../../../specs/warn-stuck-funds.md) | |
| `import`, `interface`, calls to other contracts | TESTED at most | [capability matrix](../capability-matrix.md) | UNSUPPORTED by the interpreter |
| Algorand | TESTED | goldens | No Verum contract is compared on the AVM |
| The compiler preserves meaning | UNKNOWN | the tests above found no counterexample | An open question |

## Experiments

1. **All 16 programs were compared with their contracts**: 1,600 sequences and 18,192 calls with seed 1, and 6,399 sequences and 71,965 calls with seed 4242. All agree.
2. **Eleven mistakes were planted** in the lowering or the Solidity. The comparison found all eleven in at least one program. The verifier had refused some programs for two of them, and none for the other nine.
3. **Four corrections to the verifier were undone**, one at a time. `check-verum-regressions.py` noticed each.
4. **The interpreter was run on programs that the verifier refuses.** For 13 of the 17 that were tried, it found calls that make the claim false, so those refusals are right, and not caution.
   They include a program that an earlier verifier accepted.
   In the other four the mistake is a type, a missing case, a secret that leaks, and a construct that it does not support.
5. **Random protocols with false claims were given to the verifier**: of 1000, the interpreter or the way they are made shows 770 to have one, and the verifier refused each of these claims.
   Six mistakes that it had, in old releases or put back by a patch, were all noticed.
   [The report](../evidence/false-claims/README.md) says what this does not show.

[Differential testing](differential-testing.md) has 1 and 2 in detail, and [the matrix](regression-matrix.md) has 3, and six of the programs of 4.
To repeat 4, run `verum-interp generate 1 200 16 PROGRAM`: exit code 4 is a claim that is false.

## The agent coordination example, and ERC-8001

`examples/verum/12-agent-coordination` has the shape of ERC-8001: propose, accept, ready, execute, cancel.
**It is an example for learning, and does not implement the standard.**
It has no signed intents (EIP-712), intent hashes, nonces, payloads, coordination types or `Expired` status, takes exactly two workers and one job, and does not have the interface.
`examples/erc8001-atomic-swap` uses a contract that has them.

| Property | Classification | Where |
|---|---|---|
| Execution needs both acceptances | PROVED | the invariant and `assert` in the program |
| The reward is held until the end, and nothing is left then | PROVED | the invariant; every program |
| Only a worker accepts, and only for itself; only the proposer cancels | RUNTIME_CHECKED, DIFFERENTIALLY_TESTED | `CoordinationAuthority` |
| Cancelling is possible only before both accepted | RUNTIME_CHECKED, DIFFERENTIALLY_TESTED | `CoordinationTest` |
| Execution pays each worker a share; anything else refunds the proposer | DIFFERENTIALLY_TESTED, TESTED | requirements 12-R3 to 12-R5; that these are the accounts is not proved |

## Reproduce

Needs `reachc`, `verum-interp`, `z3`, `solc` and `forge`, in the versions that `DEPS` pins; the scripts build the first two if they are not on `PATH`.

```bash
scripts/check-verum-differential.sh --self-test
scripts/check-verum-differential.sh out
SEED=4242 SEQUENCES=400 scripts/check-verum-differential.sh out-long
scripts/check-verum-regressions.py
scripts/check-verum-false-claims.py --self-test
scripts/check-verum-false-claims.py 1 260 out-false-claims
scripts/check-verum-playground.sh out-playground
scripts/check-reproduce.sh out-playground
scripts/check-goldens.py verumInterp
```

## Limits

- Sixteen programs, written by the authors of the compiler and its tests. Programs written by others may use it differently.
- Random calls show differences, and never their absence.
- A misreading in the shared parser is invisible, except to the hand-written contracts.
- The number of planted mistakes found says nothing about mistakes of other kinds.
- **That random false claims are refused does not show that the verifier is sound.** The programs are of four narrow kinds. They have no tokens, `within`, `fork`, several participants, `muldiv`, narrowing conversions, `Map.count`, arrays or seconds, and none is for Algorand or in `.rsh`.
- A result can be [checked again from its report](reproducibility.md), with the same compiler and solver. It is a report, and not a certificate that an independent checker could validate.

## Open questions

1. A small core of Verum has [a formal semantics](../formal/README.md). Can the lowering of that core be [proved to preserve it](../formal/open-obligations.md)?
2. The interpreter checks generated programs with false claims. Can the contracts of generated protocols be compared with it too?
3. Under which assumptions about time and participants can it be proved that money is always paid out?
4. Can the same traces be run on the AVM?
