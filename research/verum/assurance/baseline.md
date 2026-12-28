# Baseline

Everything under "Observed" was run on 2026-12-25 on the unmodified commit below, before any change on `research/verum-compiler-assurance`, unless it says otherwise.
Figures from earlier documents are under "Previously recorded", and were not repeated.

## Environment

| | |
|---|---|
| Commit | `1116f73aab4598ded8adbce60f2aacda6857d6e8` (`origin/main`) |
| `reachc` | 0.1.14, built from that commit |
| GHC | 9.6.7 (Stackage lts-22.44), `stack` 3.11.1 |
| Z3 | 4.12.5 |
| `solc` | 0.8.26+commit.8a97fa7a, for `paris`, with `via_ir` and 200 optimiser runs |
| Foundry | `forge` 1.10.1 |
| Python | 3.9.6 |
| Machine | macOS 26.6.2, arm64; Docker running, for Algorand's `goal` |
| Not installed | Lean, `lake`, TLC |

## Observed: tests

Every command exited with 0.

| Command | Result |
|---|---|
| `scripts/check-goldens.py` | 1,270 passed, 0 failed |
| `scripts/check-verum-playground.sh` | 17 programs verify, every rejected variant is refused, 190 Foundry tests passed, 0 failed, 0 skipped |
| `scripts/check-verum-guards.py` | of 43 guards the verifier notices the loss of 22, tests of 16, nothing of 5; of 9 other mistakes, the verifier notices 7 and tests 2 |
| `scripts/check-verum-smartbugs.py` | 8 Foundry tests passed; outcomes as recorded |
| `scripts/check-verum-interpreter.sh` (the prototype) | 7 programs agree; its self-test passes |
| `scripts/check-verified-examples.sh` | 10 examples verified and compiled |
| `scripts/check-reach-run.sh` | passed |

Not run for the baseline: shell and Haskell formatting, the grammar check, the documentation build, the post-quantum verifier, the testnet driver, the Slither comparison, and the Foundry tests of the `.rsh` examples.
CI runs these.

## Observed: performance

Measured after the work on this branch.
No file of the compiler changed, so these are the figures before and after.
Time is the best of three with `--no-smt-cache`, on an otherwise idle machine; it varies between machines.
Gas is from `forge test --isolate --match-test test_benchmark`, so each call includes the 21,000 that every transaction costs.

| Program | Theorems | Compile and verify, s | Solidity, bytes | Runtime code, bytes | Deployment gas | Gas of each call, in order |
|---|---|---|---|---|---|---|
| 01-hello | 5 | 0.44 | 29,638 | 1,573 | 525,876 | 44,784 |
| 02-calculator | 32 | 0.59 | 32,111 | 2,852 | 802,200 | 39,892; 39,905 |
| 03-health | 62 | 0.65 | 31,684 | 2,860 | 825,430 | 42,085; 41,858 |
| 04-inventory | 42 | 0.75 | 35,670 | 4,658 | 1,189,695 | 108,588; 54,787; 74,557 |
| 05-coin-toss | 47 | 0.72 | 36,634 | 3,640 | 1,113,143 | 111,549; 91,535 |
| 06-rock-paper-scissors | 57 | 0.75 | 38,450 | 3,861 | 1,160,805 | 91,589; 86,365 |
| 07-merchant-shop | 32 | 0.62 | 33,536 | 2,865 | 903,255 | 68,788; 82,072 |
| 08-escrow | 17 | 0.52 | 31,186 | 1,905 | 710,432 | 99,917 |
| 09-auction | 24 | 0.65 | 34,446 | 3,057 | 966,674 | 108,510; 81,010; 82,915 |
| 10-multisig-treasury | 87 | 1.00 | 44,191 | 5,982 | 1,596,454 | 117,040; 171,507; 123,365 |
| 11-village-granary | 94 | 0.86 | 38,767 | 4,357 | 1,152,314 | 90,210; 73,110; 93,959; 69,142 |
| 12-agent-coordination | 97 | 1.28 | 44,582 | 9,343 | 2,475,049 | 97,172; 100,060; 130,796 |
| 13-token-vault | 267 | 1.79 | 41,804 | 6,198 | 1,625,076 | 190,094; 138,794; 102,134; 101,753; 101,753 |
| merchant-treasury | 49 | 0.66 | 34,921 | 3,260 | 938,214 | 93,865; 60,107 |
| operations | 472 | 2.62 | 57,237 | 11,566 | not measured | not measured |

`runtime code` is what `solc` predicts; the deployed code can differ by some bytes, because `forge` compiles it with other metadata.

## Previously recorded, and different now

[The evaluation](../evaluation/README.md#size-and-gas) has a table of sizes and gas from an earlier compiler.
Most levels cost slightly more today: deploying `08-escrow` took 669,091 gas and now takes 710,432, and `12-agent-coordination` 2,409,211 and now 2,475,049.
`01-hello` and `03-health` cost less.
That change was already on `main`. Which commit caused it was not investigated.
The figures for `13-token-vault` are the same.

## Previously recorded, and not repeated

- The 39 repair sessions with a model ([evidence](../evidence/agent-repair/README.md)). They used requirements and examples that were corrected since, and repeating them would call a paid service.
- The deployment to Base Sepolia ([evidence](../evidence/base-sepolia-hello/README.md)).
- The post-quantum verifier: 254 theorems in 4m28s ([spec](../../../specs/verifier-branch-soundness.md#speed)).

## Assumptions of the verifier

[compiler-correctness.md](../compiler-correctness.md) and the [guarantees page](../../../docs/src/guide/verum-guarantees/index.md) have the full list. In short:

- a payment never makes the balance exceed `UInt.max` (listed in `verify.json` for tokens only);
- a token moves exactly the amount asked;
- a hash has no collisions, and a salt is random;
- Z3, its cache, `solc` and the EVM are correct, and so is everything in the compiler.

## Constructs and limits

[capability-matrix.md](../capability-matrix.md) lists the constructs of the language and how well each is tested.
Known limits: no proof that a step can happen or that money can be withdrawn, no proof that the right account is named, and few facts about a whole `Map`. At this commit an array read could also be moved out of its branch, so that the contract refused the call; that is fixed since (#205).

## The verification report

`reachc --sol` writes `NAME.main.verify.json`. Its fields at this commit:

| Field | Meaning |
|---|---|
| `vr_source`, `vr_app` | the program, by path |
| `vr_verified`, `vr_verifyArithmetic` | the result, and whether arithmetic was checked |
| `vr_theoremCount`, `vr_succeeded`, `vr_failed`, `vr_timedOut`, `vr_omittedRepeats` | counts of claims |
| `vr_modes` | failures for each assumption about who is honest |
| `vr_failures` | the claims that failed |
| `vr_assumptions` | payments in tokens that are assumed not to overflow |
| `vr_solidity` | results for companion Solidity |
| `vr_stuckFunds` | places that warning `RW0007` is about |
| `vr_compiler`, `vr_solver`, `vr_cache` | versions, and how many answers came from the cache |

It has no version of its schema, no digest of the source, imports, Solidity, ABI or bytecode, no options, no version of `solc`, and no list of the claims that were proved.
