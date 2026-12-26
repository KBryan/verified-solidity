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
| The audit | An unfinished proof could be reported as finished | The script gives it a `sorry`, a hidden `sorry`, an axiom, a proof by `native_decide` and a `partial` definition, and each is refused |

Lean's compiler is not trusted for any theorem.
It is trusted for tests, because `#guard` and `verum-fixtures` run code.

## For what the theorems say about Verum

None of this is proved.

| Part | If it is wrong | What speaks for it |
|---|---|---|
| The semantics is that of Verum | The theorems are about another language | Written from the compiler's source, and compared with the reference interpreter on 1458 cases of 18 functions |
| Verum has no other definition | There is nothing to compare with but implementations | Verum's reference is prose; what a program means is in the end what `reachc` does |
| Parser | The model has none. A program is transcribed by hand, and could be transcribed wrongly | Fixtures of the same programs agree |
| The interpreter | Fixtures could record a mistake | It is [compared with the emitted Solidity](../assurance/differential-testing.md) on the same calls. It shares the parser with the compiler, so a mistake there would be seen by neither |
| Recipients, funds, rollback | Contracts could be stuck or drained in ways that are not modelled | The model lets every recipient refuse. That a refused call changes nothing is taken from the EVM |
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

## The target machine is not the EVM

It is a stack of 256-bit words with wrapping arithmetic, division by zero that gives zero, a jump forward if zero, and a revert with a word.
There is no gas, no limit to the stack, no memory and no storage.
In `erased` mode, dividing by zero gives zero in this machine, as the opcode does.
Emitted Solidity would revert there, because `solc` tests a division also in an `unchecked` block.
For verified programs there is no difference.
