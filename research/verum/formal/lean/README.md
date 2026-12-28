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
| `Verum/Protocol/` | Ledgers and payments; contracts, steps, rollback, reachable worlds; whole histories (`History`) |
| `Verum/Examples/` | Levels 02 and 04 of the playground, the merchant treasury, the coordination example, and what holds of the last two over whole histories (`Lifetime`) |
| `Tests/` | Tests that run in the build, and the audit of axioms |
| `Import.lean` | What reads the syntax trees of the production parser, and refuses what the core does not have |
| `Fixtures.lean`, `Fixtures/` | What replays recorded cases, and the cases |
| `Statements.lean`, `comparator.json` | What the principal theorems about the language say, without proofs |
| `StatementsProtocol.lean`, `comparator-protocol.json` | The same for four theorems about protocols. Apart, because the examples need `Proofs/Arithmetic`, which `Statements.lean` states again |

Definitions specific to one example, such as the phases of a job, stay in `Examples`.

## Rules for proofs

* No `sorry`, no axiom, no `native_decide`, no `unsafe`, no `partial`. `Tests/Audit.lean` checks every declaration of `Verum`, and the build fails otherwise.
* An unfinished proof goes to [open-obligations.md](../open-obligations.md), and not into a module.
* A module that `Verum.lean` does not import would not be audited. The script checks that there is none.
* The relation `Eval` must not mention `eval`, and `Target` must not import the semantics of the source. Otherwise the theorems that relate them say nothing.

The axioms are `propext`, `Quot.sound` and `Classical.choice`, which are Lean's own.
`Tests/Audit.lean` records those of each principal theorem.

## Statements

`Statements.lean` has the statements of eleven theorems, each with `sorry`, and the predicates that they use.
`lake comparator` checks that the theorems in `Verum/` say the same, and use no other axiom.
So a theorem cannot become weaker by accident.
If it is meant to change, change both, and explain it in the pull request.
`StatementsProtocol.lean` has four more, in the same way.
Nothing imports these files, and the audit does not cover them.

The script runs the comparator without its sandbox, which needs Linux and is for proofs by somebody who is not trusted.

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
| `kind` | `expression`, `transcription` or `protocol` |
| `syntax` | of the first two: each function, as `verum-interp syntax` writes it |
| `functions` | of `transcription`: the functions that theorems are about |
| `program`, `sha256` | the source, and its digest when this was recorded |
| `accounts` | the accounts whose balances are compared |
| `origin`, `seed`, `traces`, `calls` | how the cases were made |

A case of `expression` has a `function` of the program, its `args`, and `expect`, which has a `value` or a `failure`: `overflow`, `underflow`, `divByZero`, `assertion` or `check`.
The evaluator, the guarded code and, where no obligation fails, the erased code must all give it.

The model takes the functions from `syntax`, and has no copy of its own.

A case of `transcription` has a `function`, which must be the same expression as the one in `Verum/Examples` that the theorems are about.

A case of `protocol` has `steps`.
Each has an `action`, `args`, `caller`, `payment` and `time`, may have `refuses`, a list of accounts that take no money during this call, and `expect` has what can be seen after it:

| Key | Is |
|---|---|
| `status` | `accepted` or `rejected` |
| `returns`, `transfers` | of an accepted call |
| `category` | of a rejected one: `state`, `time`, `caller`, `check`, `payment` or `recipient` |
| `state`, `terminated` | the state after the call, and whether the program has ended |
| `balanceChanges` | what each account gained or lost |

The interpreter does not know of accounts that refuse.
So the fixtures `*-refusals`, whose header has `refusals`, are its sequences, in which the script puts such a call before each one that pays: it must be refused, and nothing else may change.

The initial environment of a protocol is its first step, which is the first publication.

```bash
scripts/verum-lean-fixtures.py check     # does the interpreter still do what is recorded?
scripts/verum-lean-fixtures.py verifier  # does reachc fail to prove what can fail?
scripts/verum-lean-fixtures.py evm       # do the contracts do what is recorded for random-guarded, random-called and *-refusals?
scripts/verum-lean-fixtures.py explore 7 # all of it, on other random functions; nothing is recorded
scripts/verum-lean-fixtures.py write     # record again, after a change that is meant
```

These need `verum-interp` and `reachc`, so the first three run in the job `verum-semantics` of `ci.yml`, and not in the workflow for Lean.
CI never records anything.

`random-claims.verum`, `random-guarded.verum` and `random-called.verum` are made by `scripts/verum_functions.py` from seed 1.
`check` also tests that they are what it makes.

A disagreement has one of these causes, and the first thing to do is to find out which:
the model is wrong about Verum;
the interpreter is;
a program was transcribed wrongly by hand;
the exporter or `Import.lean` is wrong;
`reachc` is;
the program has changed since;
or the specification allows both, and has to be made clearer.
