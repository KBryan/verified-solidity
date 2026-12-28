# What has to be right

A theorem in this directory is only as good as what is listed here.
Each part says what goes wrong if it is wrong, and what speaks for it.

## For the theorems themselves

| Part | If it is wrong | What speaks for it |
|---|---|---|
| Lean's kernel, 4.37.1 | A false statement could be accepted | It is small and widely used. nanoda, a checker written by others in another language, accepts the same proofs (`scripts/check-verum-lean.sh --independent`) |
| Lean's elaborator | A theorem could say something else than its text seems to | Reading the definitions. It is not trusted for the proofs |
| `propext`, `Quot.sound`, `Classical.choice` | The logic would be inconsistent | They are the standard axioms of Lean. The audit finds no other one in any declaration |
| Dependencies | — | There are none but Lean's own library, whose theorems the checkers check too |
| Statements | A theorem could come to say less, and still be proved | `lake comparator` compares eleven of them with `Statements.lean`, and four about protocols with `StatementsProtocol.lean`. The language, the research compiler and the models of the contracts are imported there, so a change of those is not noticed. The self-test weakens two theorems and a definition, and each is refused |
| The audit | An unfinished proof could be reported as finished | The script gives it a `sorry`, a hidden `sorry`, an axiom, a proof by `native_decide` and a `partial` definition, and each is refused |

Lean's compiler is not trusted for any theorem.
It is trusted for tests, because `#guard` and `verum-fixtures` run code.

## For what the theorems say about Verum

None of this is proved.

| Part | If it is wrong | What speaks for it |
|---|---|---|
| The semantics is that of Verum | The theorems are about another language | Written from the compiler's source, and compared with the reference interpreter on 6318 cases of 78 functions, 60 of them random, and once on [216000 cases of 1500](../evidence/correspondence/README.md) |
| Verum has no other definition | There is nothing to compare with but implementations | Verum's reference is prose; what a program means is in the end what `reachc` does |
| Parser | The model, the interpreter and `reachc` all read what it gives, so none of them would notice a mistake | Tests of the parser, and reading |
| `verum-interp syntax` and `Import.lean` | The model would have another function than the program | Each refuses by name what it does not know. The results of the function that was read are compared with those of the interpreter, which does not use them. 15 wrong fixtures of this kind are refused |
| Transcriptions by hand: level 04, the treasury and the coordination example | The theorems would be about another program | Fixtures of the same programs agree. Those of level 02 are compared with the parser's tree |
| The scripts that record and compare | A disagreement could be missed | `check-verum-lean.sh`, and `--self-test` of `check-verum-differential.sh` and `verum-correspondence.py`, give them wrong input. CI never records again |
| The interpreter | Fixtures could record a mistake | It is [compared with the emitted Solidity](../assurance/differential-testing.md) on the same calls. It shares the parser with the compiler, so a mistake there would be seen by neither |
| Recipients, funds, rollback | Contracts could be stuck or drained in ways that are not modelled | The model lets every recipient refuse, and agrees with two contracts when one does. That a refused call changes nothing is taken from the EVM, and tested on the stored state |
| No reentrancy | A step could begin inside another | The emitted contract refuses that; it is not modelled |
| No ether is forced into the contract | `balance() == treasury` is false of the account | Reach tracks the balance in its own state |

## For a contract that is deployed

These are the same with and without this work, and no theorem here removes any of them.

| Part | Trusted for |
|---|---|
| Haskell lexer, parser and lowering of Verum | Giving Reach the program that was written |
| Reach's evaluator, linearizer and projection | Giving the verifier and the backend the same program |
| The verifier's encoding, and Z3 | Proving only what is true. `Verified` is a hypothesis of `verified_erasure`, and Z3 is what is believed to establish it |
| The Solidity generator and `stdlib_reach.sol` | Emitting what was verified |
| `solc` | Compiling it |
| The EVM and the chain | Running it |

[compiler-correctness.md](../compiler-correctness.md) says more about each.

What there is besides trust, what is not proved, and what would need less trust:

| Part | Independent evidence | Not proved | Would reduce it |
|---|---|---|---|
| Language specification | Three readings agree: compiler, interpreter, model | That the prose says the same | Somebody else reads it |
| Parser | None: it is shared | All | A second parser |
| Lowering | Calls on the contract and on the interpreter | All | A validator that is proved |
| Interpreter | The model and the contracts agree with it | All | It is only for tests |
| Lean definitions, kernel | Fixtures; nanoda | That they are Verum | — |
| Claims, and Z3 | False claims of the fixtures and of the regression cases are not proved. **A kind of claim that was never made was found on 2026-12-27** | All | A model of the claims; certificates |
| Solidity generator, `solc`, EVM | Calls on a local EVM | All | A formal semantics of the EVM |
| Fixtures and test scripts | Self-tests; 25 seeds | That the cases are enough | Programs of other kinds |
| Files that are deployed | [`check-mainnet-readiness.py`](../mainnet/README.md), `reachc --reproduce` | — | — |

## The target machine is not the EVM

It is a stack of 256-bit words with wrapping arithmetic, division by zero that gives zero, a jump forward if zero, and a revert with a word.
There is no gas, no limit to the stack, no memory and no storage.
In `erased` mode, dividing by zero gives zero in this machine, as the opcode does.
Emitted Solidity would revert there, because `solc` tests a division also in an `unchecked` block.
For verified programs there is no difference.
