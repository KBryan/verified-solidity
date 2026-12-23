# Verum research

Verum aims to be safer than Solidity, easier than Reach, and predictable for AI agents.
These are goals.
This directory records which of them have evidence, and what the evidence is.

| Document | Answers |
|---|---|
| [philosophy.md](philosophy.md) | What decides whether a feature belongs in Verum? |
| [capability-matrix.md](capability-matrix.md) | What works today, and how well is it tested? |
| [compiler-correctness.md](compiler-correctness.md) | What does "verified" rest on, and what could make it wrong? |
| [design-decisions/](design-decisions/0001-structured-diagnostics.md) | Why is it built this way? |
| [proposals/](proposals/README.md) | What might change? Nothing there is supported syntax |
| [evaluation/](evaluation/README.md) | How do the thirteen playground contracts do, layer by layer? |
| [evidence/](evidence/merchant-treasury/README.md) | Recorded experiments, with the programs |
| [evidence/base-sepolia-hello](evidence/base-sepolia-hello/README.md) | Does a verified contract run on a public chain? |

Documentation for users is in `docs/src/guide`: `verum`, `verum-reference`, `verum-guarantees`, `verum-agents` and `compiler-diagnostics`.
The programs are in `examples/verum`.

## Which goals have evidence?

| Goal | Evidence so far | Not shown |
|---|---|---|
| Safer than Solidity | Thirteen programs with a plausible mistake are each rejected, with no Solidity emitted. Of 36 guards, the verifier notices when 18 are removed. The contracts agree with hand-written ones on random calls | No comparison with Solidity's analysis tools. Missing authorization, and approvals that do not say what they approve, are not caught |
| Easier than Reach | None measured | Any comparison of people or agents writing the same contract in both |
| Predictable for agents | One generated contract and one repair, both successful. A harness for 13 repair tasks is ready and has not been run | How often it works, on harder contracts, and compared with other languages |

Not started: the comparison with other languages, the runs of the agent benchmark, and experiments with token standards.
