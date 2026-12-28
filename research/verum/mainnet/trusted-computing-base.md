# What a deployed contract rests on

Status on 2026-12-28.
[compiler-correctness.md](../compiler-correctness.md) has the reasons, and [the Lean document](../formal/trusted-computing-base.md) says what the theorems rest on.
This one is for somebody who decides about a deployment.

## From the program to the chain

| Part | If it is wrong | What would show it | What does not |
|---|---|---|---|
| Verum's parser | Another program is verified | Reading the program that `reachc` reports; behavioural tests | The differential check, which shares it |
| Lowering to Reach | The same | The differential check | The verifier |
| Reach's evaluator, linearizer and optimizer | The verifier and the backend see other programs | The differential check | The verifier |
| The claims, and their encoding for Z3 | Something false is proved | Programs with a mistake that must be refused; removed guards. **It has been wrong before** | Successful compiles |
| Z3 4.12.5 | The same | Nothing: there is no certificate and no second solver | |
| The cache of answers | The same, for whoever can write to it | `--no-smt-cache` | The default options |
| The Solidity generator, and `stdlib_reach.sol` | The contract does something else. Proved arithmetic has no test at run time, so a mistake is silent | The differential check, and tests on the exact bytecode | The verifier |
| solc 0.8.26, via IR | The same | Tests on the exact bytecode | A second compile, which repeats the mistake |
| The report, and the files | A reviewer looks at another contract | `scripts/check-mainnet-readiness.py`, `reachc --reproduce` | `vr_verified` alone |
| The build of `reachc`, and its dependencies | Any of these | The commit in the report of a release | Reports of other builds, which have none |

## From the chain

| Assumed | Consequence if not |
|---|---|
| The EVM runs the code as on the local chains | Any |
| No payment makes a balance exceed `UInt.max` | An addition wraps around. For ETH this cannot happen, as there is not enough of it |
| A recipient accepts a payment | The step that pays it is refused, for everybody whom it pays |
| Whoever must act does so | The money stays |
| Transactions are included in time | A deadline passes |
| Whoever deploys gives the right arguments | The wrong account has the rights. Nothing can be corrected |
| Keys are safe | Whoever has one can do what its owner can |
| Other contracts and tokens do what the program says of them | Any. `vr_assumptions` lists them; the six reference contracts have none |

## What was removed

Before 2026-12-26, the report's list of companions had to be trusted, as had the assumption that nobody changed a file during a compile, and that the bytecode in the report does what Foundry's own build of the source does.
These are now checked.
Since 2026-12-28 it is also checked that every app that a contract deploys has a report of its own, and that the bytecode in the parent is the one in that report.
Nothing else in the tables became smaller: more tests make a mistake less likely, and remove no part.
