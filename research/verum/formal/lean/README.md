# Verum Core in Lean 4

Lean 4.37.1, pinned in `lean-toolchain`, and no other dependency.
Mathlib is not used: what is needed of arithmetic is in Lean's own library.

```bash
lake build                            # everything; warnings are errors
lake exe verum-fixtures Fixtures/*.jsonl
../../../../scripts/check-verum-lean.sh
```

## Where things are

| Path | Has |
|---|---|
| `Verum/Core/` | Words and checked arithmetic, syntax, values, typing rules, type checker, `eval` and `Eval` |
| `Verum/Proofs/` | Arithmetic, correspondence, determinism, type safety, soundness of the type checker |
| `Verum/Compiler/` | The stack machine, the compiler, the simulation (`Preservation`), and the theorems for whole expressions (`Correctness`) |
| `Verum/Protocol/` | Ledgers and payments; contracts, steps, rollback, reachable worlds |
| `Verum/Examples/` | Levels 02 and 04 of the playground, the merchant treasury, the coordination example |
| `Tests/` | Tests that run in the build, and the audit of axioms |
| `Fixtures.lean`, `Fixtures/` | What replays recorded cases, and the cases |

Definitions specific to one example, such as the phases of a job, stay in `Examples`.

## Rules for proofs

* No `sorry`, no axiom, no `native_decide`, no `unsafe`, no `partial`. `Tests/Audit.lean` checks every declaration of `Verum`, and the build fails otherwise.
* An unfinished proof goes to [open-obligations.md](../open-obligations.md), and not into a module.
* A module that `Verum.lean` does not import would not be audited. The script checks that there is none.
* The relation `Eval` must not mention `eval`, and `Target` must not import the semantics of the source. Otherwise the theorems that relate them say nothing.

The axioms are `propext`, `Quot.sound` and `Classical.choice`, which are Lean's own.
`Tests/Audit.lean` records those of each principal theorem.

## Fixtures

A fixture is a recorded result of the [reference interpreter](../../assurance/reference-interpreter.md), in a format that any implementation can read.
`scripts/verum-lean-fixtures.py` asks the interpreter; the model only reads.
Neither uses code of the other.

Format `verum-conformance/1`: one JSON object on each line.
Numbers of the program are strings, because they do not fit in a double.
The first line is a header:

| Key | Is |
|---|---|
| `format` | `verum-conformance/1`. Another one is refused |
| `semantics` | `verum-core/1`, the version of the semantics |
| `kind` | `expression` or `protocol` |
| `program`, `sha256` | the source, and its digest when this was recorded |
| `accounts` | the accounts whose balances are compared |
| `origin`, `seed`, `traces`, `calls` | how the cases were made |

A case of `expression` has a `function` of the program, its `args`, and `expect`, which has a `value` or a `failure`: `overflow`, `underflow`, `divByZero`, `assertion` or `check`.
The evaluator, the guarded code and, where no obligation fails, the erased code must all give it.

A case of `protocol` has `steps`.
Each has an `action`, `args`, `caller`, `payment` and `time`, and `expect` has what can be seen after it:

| Key | Is |
|---|---|
| `status` | `accepted` or `rejected` |
| `returns`, `transfers` | of an accepted call |
| `category` | of a rejected one: `state`, `time`, `caller`, `check` or `payment` |
| `state`, `terminated` | the state after the call, and whether the program has ended |
| `balanceChanges` | what each account gained or lost |

The initial environment of a protocol is its first step, which is the first publication.

```bash
scripts/verum-lean-fixtures.py check     # does the interpreter still do what is recorded?
scripts/verum-lean-fixtures.py verifier  # does reachc fail to prove just what can fail?
scripts/verum-lean-fixtures.py write     # record again, after a change that is meant
```

These need `verum-interp` and `reachc`, so CI for Lean does not run them.

A disagreement has one of these causes, and the first thing to do is to find out which:
the model is wrong about Verum;
the interpreter is;
a program was transcribed wrongly by hand;
the program has changed since;
or the specification allows both, and has to be made clearer.
