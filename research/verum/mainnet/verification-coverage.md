# What is proved, tested or assumed

Status on 2026-12-28, for Verum compiled with `--sol`.

| Class | Means |
|---|---|
| PROVED | Z3 proves it for each program, about Reach's intermediate program. That the Solidity does the same is a row of its own |
| RUNTIME_ENFORCED | The contract tests it, and reverts |
| DIFFERENTIALLY_TESTED | Agrees with a second implementation on the calls that were tried |
| INTEGRATION_TESTED | Tests of the emitted contract on a local EVM |
| ASSUMED | Taken as true |
| UNSUPPORTED | Cannot be written |
| UNKNOWN | Nothing says that it holds |

A row has the class of its weakest necessary part.
What is tested is never called proved.

| Property | Class | Evidence | Not covered |
|---|---|---|---|
| Arithmetic overflow | PROVED | Claims `add overflow` and `mul overflow`; `sol_only` tests in `Test_Compiler.hs` | That a payment makes the balance exceed `UInt.max` is ASSUMED not to happen, in `vr_networkAssumptions` |
| Arithmetic underflow | PROVED | Claim `sub wraparound`; [02-calculator](../../../examples/verum/02-calculator) | |
| Division by zero | PROVED | Claim `div by zero`; solc also tests it when run | |
| Refinement satisfaction | PROVED | A refinement becomes an `assert`; [03-health](../../../examples/verum/03-health) | Refinements where Reach would assume or ignore them are refused, so UNSUPPORTED |
| Match exhaustiveness | RUNTIME_ENFORCED | The compiler refuses a match that leaves out a case: [04-inventory](../../../examples/verum/04-inventory). An unknown tag from a caller reverts. No solver takes part | |
| Balance sufficiency | PROVED | Claim `balance sufficient for transfer` | About the balance that the contract tracks. That the account has at least as much is tested: `Balance.t.sol` |
| Token conservation | ASSUMED | The tracked amounts are PROVED. Transfers are checked at run time by what the token returns and by balances; `Vault` tests in `Playground.t.sol` | A token with a fee or changing balances: [`test_known_limit_a_token_with_a_fee…`](../../../examples/verum/foundry-test/test/Playground.t.sol) |
| Participant authorisation | RUNTIME_ENFORCED | `require` on the caller, and claims about `by` and `allowing`; each function and caller in `Authority.t.sol` | Whether the program names the right account |
| State-transition correctness | DIFFERENTIALLY_TESTED | Stated invariants are PROVED. The rest: [differential testing](../assurance/differential-testing.md), 100 sequences for each of 17 programs | Rules that nobody stated; sequences longer than 16 calls. For two programs, [5000 sequences and every state variable](../evidence/correspondence/README.md) |
| Withdrawal availability | UNKNOWN | For the playground INTEGRATION_TESTED in `Liveness.t.sol`; warning RW0007 for one absent party | Two absent parties, and recipients that refuse: such a call is refused and changes nothing, which is tested, but nothing says that another way is left |
| Contract termination | UNKNOWN | Each step is finite, which the compiler enforces. That nothing is left at the end is PROVED | Whether the end is reached |
| External contract behaviour | ASSUMED | `vr_assumptions` lists each. Companions are analysed by SMTChecker | What a `Refine` says of an answer is tested at run time, and not proved |
| Transaction ordering | UNKNOWN | [SmartBugs ports](../evidence/smartbugs/README.md) | Front-running and delay are for the author |
| Deadline semantics | INTEGRATION_TESTED | `Liveness.t.sol` tries the block before, at and after each; the interpreter agrees | Time is a block number. Its length is ASSUMED |
| Compiler translation correctness | DIFFERENTIALLY_TESTED | The same 17 programs, [1500 random functions](../evidence/correspondence/README.md), and [mutations that the check finds](../assurance/differential-testing.md#can-it-find-anything) | All other programs. The parser is shared by both sides |
| solc correctness | ASSUMED | The tests run what it makes | |
| Which apps a contract deploys | INTEGRATION_TESTED | `vr_deploys`, the gate `deployedApps`, `Test_Artifacts.hs` | What they do is ASSUMED |
| Deployment artefact integrity | INTEGRATION_TESTED | `Test_Artifacts.hs`, `Test_Reproduce.hs`, `scripts/check-mainnet-readiness.py` | A compiler that is itself tampered with; other machines |

## How the comparison works, and what it is not

`verum-interp` runs a program from its syntax tree, and shares with the compiler only the parser.
The same random calls go to it and to the emitted contract, and what they accept, return, pay and hold must be the same.
Hand-written contracts in `Differential.t.sol` are a second model for the playground.
The programs cover unsigned arithmetic at its limits, rounding, booleans, conditionals, data types, matches, refinements, functions, participants, payments, deadlines, and calls that revert.
`muldiv` is not among them: it has Foundry tests with random numbers, in [muldiv-bank](../../../examples/muldiv-bank/foundry-test/Muldiv.t.sol), and [regressions](../assurance/regression-matrix.md) of the verifier.
Agreement on some calls is a test, and not a proof.
