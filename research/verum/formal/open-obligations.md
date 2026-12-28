# What is not proved

No module has an unfinished proof.
What is missing is here, with what it would take.

## Towards the production compiler

The long-term aim is that for every supported, well-typed program `P` and admissible state `σ`, what can be seen of the source is what can be seen of the emitted contract.
The proved theorem has this form for a small language and a machine of our own.
In between are these steps, each of which is a piece of work.

| # | Obligation | What it takes |
|---|---|---|
| 1 | The parser gives the syntax that the model means | **Done for pure functions and API handlers without state**: `verum-interp syntax` writes the tree and `Import.lean` reads it. Left are records, data types, `match` and protocols. That the parser itself is right is not shown by this |
| 2 | A semantics of the Reach that the lowering writes | A model of the part of Reach that Verum uses: `const`, `switch`, `parallelReduce`, `commit`. Larger than all there is here |
| 3 | `Reach.Verum.Lower` preserves meaning | Either a model of it in Lean and a proof (and then tests that the model is the Haskell code), or a check of each output by a validator that is proved. The second leaves the Haskell code alone, and is recommended |
| 4 | The verifier's obligations imply `Verified` | A model of the claims that `Reach.Verify` makes, with `UInt.max` unknown |
| 5 | Z3's answers | Proof certificates, checked by Lean, instead of trust |
| 6 | Reach's later passes and the Solidity generator | The same choice as in 3 |
| 7 | Solidity and the EVM | An existing formal semantics of the EVM, instead of the stack machine |

## In the language

| Obligation | Why it is open |
|---|---|
| Records, data types and `match` in the compiler | A value would take several words, so the relation between values and the stack has to be generalised |
| Exhaustiveness as `reachc` judges it | `Arms.cover` refuses some matches with nested patterns that `reachc` accepts |
| `==` on data types and `()` | [The implementations differ](../../../specs/verum-core-semantics.md#where-the-implementations-differ); the interpreter has to support it first |
| Refinement types | A refinement is an `assert` where a value is bound. The typing rules would need predicates |
| Tuples, arrays, `Option`, addresses, bytes, wide and signed integers | More of the same kind, except arrays, whose bounds are obligations |

## In protocols

| Obligation | Why it is open |
|---|---|
| Programs with `parallel`, `fork`, `loop`, several steps | A `Contract` is one `reduce` and what follows it. A general one is a graph of states |
| The bodies of the two contracts are Lean functions, and not expressions of the core | They need addresses and transfers in the core. Until then, the theorems about expressions and those about contracts are not connected |
| Maps, tokens, views, events, commitments | Not modelled |
| Liveness | `no_liveness` shows that it needs assumptions: that recipients accept, and that somebody calls. `execute_enabled` and `merchant_can_empty` say only that a call would be accepted |
| Reentrancy | The model has no other contracts |
| Fees | Not modelled, so "nothing changes" does not include what the sender of a refused call pays |

## In the evidence

| Gap | What it takes |
|---|---|
| Four programs of fourteen are modelled, and three of them by hand | More models, or the rest of obligation 1 |
| Random functions have no `match`, records, refinements or `muldiv` | The generator would make them, and `Import.lean` read them |
| The fixtures and the model were written by one author, from the same source | Somebody else reads [the semantics](../../../specs/verum-core-semantics.md) against the language reference |
| Callers without funds are compared with nothing | The interpreter would have to model them |
| A disagreement in more than two protocols would be seen only through balances, answers and views | A model for each, or [protocols from the core](../proposals/README.md#5-protocols-from-the-core) |

## Next

Obligation 3, as a validator for the pure functions of the core, which can now be read from the production parser.
[production-correspondence.md](production-correspondence.md#outstanding-by-priority) has the order after that.
That would be the first theorem that says something about the output of the production compiler.
