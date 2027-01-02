# Verum research

Verum aims to be safer than Solidity, easier than Reach, and predictable for AI agents.
These are goals.
This directory records which of them have evidence, and what the evidence is.

| Document | Answers |
|---|---|
| [philosophy.md](philosophy.md) | What decides whether a feature belongs in Verum? |
| [capability-matrix.md](capability-matrix.md) | What works today, and how well is it tested? |
| [compiler-correctness.md](compiler-correctness.md) | What does "verified" rest on, and what could make it wrong? |
| [assurance/](assurance/README.md) | Does the contract do what the program says? How is that tested, and what would the tests miss? |
| [mainnet/](mainnet/README.md) | Is the output ready for Ethereum mainnet? What was checked, and what is left? |
| [formal/](formal/README.md) | Has the language a mathematical meaning, and what is proved about it? |
| [lowering-review.md](lowering-review.md) | Was the step from Verum to Reach reviewed, and what was found? |
| [design-decisions/](design-decisions/0001-structured-diagnostics.md) | Why is it built this way? |
| [proposals/](proposals/README.md) | What might change? Nothing there is supported syntax |
| [evaluation/](evaluation/README.md) | How do the playground contracts do, layer by layer? |
| [evidence/](evidence/merchant-treasury/README.md) | Recorded experiments, with the programs |
| [evidence/hunt](evidence/hunt/README.md) | Does `verum-hunt` notice mistakes that are known to be in a deployed contract? |
| [evidence/correspondence](evidence/correspondence/README.md) | Do the parser, the interpreter, the Lean model, the verifier and the contracts agree on 25 seeds? |
| [evidence/false-claims](evidence/false-claims/README.md) | Does the verifier refuse the false claims of 1000 random protocols, and would mistakes that it had be noticed? |
| [evidence/muldiv-divisor](evidence/muldiv-divisor/README.md) | Is every `muldiv` claimed not to divide by zero, and what could go wrong when it was not? |
| [evidence/base-sepolia-hello](evidence/base-sepolia-hello/README.md) | Does a verified contract run on a public chain? |

Documentation for users is in `docs/src/guide`: `verum`, `verum-reference`, `verum-guarantees`, `verum-agents`, `verum-hunt` and `compiler-diagnostics`.
The programs are in `examples/verum`.

## Which goals have evidence?

| Goal | Evidence so far | Not shown |
|---|---|---|
| Safer than Solidity | Thirteen programs with a plausible mistake are each rejected, with no Solidity emitted. Of 43 guards, the verifier notices when 22 are removed. The contracts agree with hand-written ones on random calls. In Solidity, the same thirteen mistakes are [reported by solc, Slither and SMTChecker](evidence/solidity-tools/README.md) in 5 cases, or in 12 if the author writes the right property | Most kinds of mistake. In a [sample of 19 that others chose](evidence/smartbugs/README.md), Verum stops 10, stops 3 more if the rule is stated, and accepts 5. Missing authorization, and approvals that do not say what they approve, are not caught |
| Easier than Reach | None measured | Any comparison of people or agents writing the same contract in both |
| Predictable for agents | One model repaired 32 of 39 rejected programs [as the tests require](evidence/agent-repair/README.md), at the first answer. The other 7 also changed what the contract does | Harder repairs, other models, and other languages |

Not started: the comparison with languages other than Solidity, and experiments with token standards.
