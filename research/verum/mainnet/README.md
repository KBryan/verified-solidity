# Is Verum ready for Ethereum mainnet?

Status on 2026-12-26, for commit `9f35ada` and the corrections that came with this document.

**No contract is a `MAINNET_CANDIDATE`.**
Three reference contracts are `TESTNET_READY`, which is the result of a script and not an approval.
Nobody independent has reviewed the compiler or the contracts.
Nothing here is an audit, and nothing was deployed outside a local machine.

| Document | Answers |
|---|---|
| This one | What was checked, what was wrong, what is left? |
| [verification-coverage.md](verification-coverage.md) | For each property: is it proved, tested or assumed? |
| [trusted-computing-base.md](trusted-computing-base.md) | What must be right, and what would show that it is not? |
| [contracts.json](contracts.json) | What must each reference contract do, and how is that known? |
| [readiness.json](readiness.json) | What did the script find? |

## Baseline

macOS 26.6.2 on arm64, GHC 9.6.7 (lts-22.44), Z3 4.12.5, solc 0.8.26+commit.8a97fa7a, Foundry 1.10.1, compiler 0.1.15.
`--sol` gives solc these settings, and records them in the report: `paris`, `viaIR`, optimizer with 1 run, no metadata hash, no revert strings.

Before any change, everything passed: 1457 golden and unit tests, 207 Foundry tests of the playground, 66 regressions, the differential check of 17 programs, 10 curated examples, the SmartBugs ports, and the ledger of 43 guards.
Lean is not installed on this machine, so its proofs were not checked again here; CI does that when they change.

All 43 Verum programs did what they should.
23 were verified, with 2766 claims, and 20 with a mistake were refused, with no Solidity.
No claim was undecided, and no program timed out.
The last two rows are new, and were compiled with the same unmodified compiler.

<details><summary>Each program</summary>

Seconds are for the whole compile without the cache, with five at once.
A program without numbers was refused before the verifier.
Paths are in `examples/verum` or `examples`.

| Program | Result | Proved | Failed | Undecided | Seconds | Creation / runtime bytes |
|---|---|---|---|---|---|---|
| `01-hello/index` | verified | 5 | 0 | 0 | 1.0 | 2259 / 1500 |
| `01-hello/rejected-type` | refused | — | — | — | 0.3 | — |
| `02-calculator/index` | verified | 32 | 0 | 0 | 1.2 | 3493 / 2734 |
| `02-calculator/rejected-average` | refused | 6 | 2 | 0 | 0.5 | — |
| `03-health/index` | verified | 62 | 0 | 0 | 1.3 | 3586 / 2739 |
| `03-health/rejected-overheal` | refused | 20 | 2 | 0 | 0.2 | — |
| `04-inventory/index` | verified | 42 | 0 | 0 | 1.1 | 5265 / 4499 |
| `04-inventory/rejected-missing-case` | refused | — | — | — | 0.0 | — |
| `05-coin-toss/index` | verified | 47 | 0 | 0 | 1.0 | 4598 / 3587 |
| `05-coin-toss/rejected-early-reveal` | refused | 27 | 1 | 0 | 0.1 | — |
| `06-rock-paper-scissors/index` | verified | 57 | 0 | 0 | 1.1 | 4819 / 3808 |
| `06-rock-paper-scissors/rejected-draw` | refused | 52 | 2 | 0 | 0.3 | — |
| `07-merchant-shop/index` | verified | 32 | 0 | 0 | 0.8 | 4096 / 2777 |
| `07-merchant-shop/rejected-oversell` | refused | 13 | 2 | 0 | 0.1 | — |
| `08-escrow/index` | verified | 17 | 0 | 0 | 0.7 | 2811 / 1856 |
| `08-escrow/rejected-stuck-funds` | refused | 7 | 2 | 0 | 0.1 | — |
| `09-auction/index` | verified | 24 | 0 | 0 | 0.9 | 4103 / 2967 |
| `09-auction/rejected-keeps-losing-bid` | refused | 28 | 2 | 0 | 0.2 | — |
| `10-multisig-treasury/index` | verified | 87 | 0 | 0 | 1.5 | 7443 / 5819 |
| `10-multisig-treasury/rejected-one-owner` | refused | 88 | 4 | 0 | 0.6 | — |
| `11-village-granary/index` | verified | 136 | 0 | 0 | 1.8 | 5093 / 4169 |
| `11-village-granary/rejected-no-members` | refused | 26 | 3 | 0 | 0.3 | — |
| `12-agent-coordination/index` | verified | 97 | 0 | 0 | 1.9 | 11725 / 9098 |
| `12-agent-coordination/rejected-early-execute` | refused | 90 | 4 | 0 | 0.7 | — |
| `13-token-vault/index` | verified | 267 | 0 | 0 | 2.7 | 7875 / 6178 |
| `13-token-vault/rejected-no-cap` | refused | 253 | 3 | 0 | 1.9 | — |
| `13-token-vault/rejected-no-debit` | refused | 248 | 3 | 0 | 1.8 | — |
| `13-token-vault/rejected-withdraw-all` | refused | 258 | 3 | 0 | 1.8 | — |
| `14-pull-auction/index` | verified | 548 | 0 | 0 | 4.3 | 6815 / 5580 |
| `14-pull-auction/rejected-collects-twice` | refused | 520 | 4 | 0 | 3.3 | — |
| `14-pull-auction/rejected-forgets-the-loser` | refused | 502 | 4 | 0 | 3.0 | — |
| `foundry-test/caller-rules` | verified | 291 | 0 | 0 | 2.4 | 11859 / 11018 |
| `foundry-test/operations` | verified | 472 | 0 | 0 | 3.7 | 12320 / 11174 |
| `merchant-treasury/corrected` | verified | 49 | 0 | 0 | 0.8 | 4058 / 3138 |
| `merchant-treasury/index` | verified | 49 | 0 | 0 | 0.8 | 4058 / 3138 |
| `merchant-treasury/rejected-overspend` | refused | 44 | 3 | 0 | 0.3 | — |
| `sale-verum/index` | verified | 138 | 0 | 0 | 1.2 | 5070 / 4076 |
| `evm-features-verum/index` | verified | 133 | 0 | 0 | 1.7 | 9845 / 7640 |
| `evm-features-verum/rejected-trusts-the-answer` | refused | 10 | 2 | 0 | 0.1 | — |
| `evm-features-verum/block-hash` | verified | 10 | 0 | 0 | 0.6 | 3099 / 1981 |
| `evm-features-verum/beacon-root` | verified | 10 | 0 | 0 | 0.6 | 2985 / 1935 |
| `spending-limit-verum/index` | verified | 161 | 0 | 0 | 1.8 | 5892 / 4657 |
| `spending-limit-verum/rejected-counts-one-payment` | refused | 147 | 8 | 0 | 1.0 | — |

</details>

## Defects

Each was reproduced on the unmodified compiler.
For all but D4 it ended with 0 and wrote `vr_verified: true`; D4 is about what is left after a compile that fails.
None put wrong code into a contract: the 110 files that the 43 programs give are the same before and after the corrections.
They made the report, which is what a reviewer relies on, say something false.
`hs/test/Reach/Test_Artifacts.hs` has 21 tests; 11 of them failed before.

| | Defect | Now |
|---|---|---|
| D1 | `a/Vault.sol:Vault` and `b/Vault.sol:Vault` were copied to one file, and the report gave it as the source of both. On macOS, `Vault` and `VAULT` too | Refused, if the sources differ, or the files that they import |
| D2 | A companion that changed during the proofs was copied as it was afterwards | The copy has the bytes that were compiled, or the compile fails |
| D3 | SMTChecker read the companion again, so it could analyse another file than was compiled | Its digests are compared with those of the compiled source |
| D4 | Without `--sol`, an old `verify.json` that said `verified` stayed after a syntax error, a type error, or a failure of solc | Removed before anything can fail |
| D5 | An app that deploys another had its companions listed for the other one | Listed for its own app |
| D6 | A companion outside every app was listed only for the first | Listed for each |

The changes are in `hs/src/Reach/Connector/`, `Compiler.hs` and `Eval.hs`, which are high-risk files, and need a review by a person.

One gap was in the tests.
Foundry compiled the emitted Solidity with other settings than the compiler, so **no test ran the bytecode whose digest is in the report**.
`scripts/emitted_bytecode.py` now gives the tests exactly that bytecode, in the playground, the differential check and the assessment.
All tests pass on it too, with Foundry 1.10.1 and 1.11.0.
The first version of the script put the bytecode into Foundry's `out/`.
Foundry 1.11.0 noticed the change and compiled its own again, so the playground passed in CI without testing the right bytecode; the other two checks failed, which is how it was found.
The tests now run in a folder without the contracts, where a missing or different file makes them fail.

### Not reproduced

- After `--sol` failed for any reason that was tried (syntax, type, false claim, solver that gives up, solc, companion), nothing that says `verified` was left.
- After SIGINT nothing was left. After SIGTERM and SIGKILL there was a `.sol` without `verify.json`, as documented.
- Two compiles in different folders gave the same Solidity, ABI, error table, report, creation and runtime bytecode, for the three contracts. No nondeterminism was found.

### Left as they are

- Apps whose names differ only in case, such as `main` and `Main`, overwrite each other's files on macOS.
- Files that a companion imports are listed with their digests, but not copied. A relative import from a subfolder is refused.
- A compiler that was not built for a release writes `commit: null`, so its reports do not identify it.
- The cache of solver answers is on by default, and is trusted. Use `--no-smt-cache` for a contract that matters; the assessment does.

## Reference contracts

[contracts.json](contracts.json) has their properties, evidence and assumptions.
Gas is for one transaction with the emitted bytecode, on a local EVM.

| | A: escrow | B: treasury with a limit | C: coordination |
|---|---|---|---|
| Program | [08-escrow](../../../examples/verum/08-escrow/index.verum) | [spending-limit-verum](../../../examples/spending-limit-verum/README.md) | [12-agent-coordination](../../../examples/verum/12-agent-coordination/index.verum) |
| Claims proved | 17 | 161 | 97 |
| Creation / runtime bytes | 2811 / 1856 | 5892 / 4657 | 11725 / 9098 |
| Gas to deploy, `paris` | 672 172 | 1 291 917 | 2 368 341 |
| Gas of calls | decide 99 993 | fund 108 556, spend 142 707, close 97 850 | accept 97 626 and 100 514, execute 131 042 |
| Random calls compared with the interpreter | 390 | 1054 | 774 |
| Differences | none | none | none |
| Result | `TESTNET_READY` | `TESTNET_READY` | `TESTNET_READY` |

What stands between them and a real deployment, beside the general points below:

- **A**: only the buyer can end it, so a buyer who never acts leaves the deposit there forever. The compiler warns of it. This escrow should not hold real money.
- **B**: twice the limit can leave within two blocks, around the end of a period. If the owner and the spender both lose their keys, the money stays, and nothing warns of that.
- **C**: has the shape of ERC-8001 and does not implement it: there are no signed intents, hashes, nonces or payloads. A worker that refuses money blocks the other's share.

Nothing had to be added to the language for them.

## Deployment

The script deploys each contract on local chains with the rules of `paris`, `prague` and `osaka`, with real constructor arguments.
The code that is then on the chain is, byte for byte, what solc makes from the report.
It checks the ABI, the digests, and the limits of EIP-170 and EIP-3860.
The contracts have no libraries, no immutables, and call no other contract except to pay.
All of this was on one machine.
[Another pull request](https://github.com/KBryan/verified-solidity/pull/176) reproduces reports between Linux and macOS.

## What the results mean

| Result | Means |
|---|---|
| `BLOCKED` | A check failed |
| `RESEARCH_ONLY` | Something could not be checked |
| `TESTNET_READY` | All checks passed, but the compiler is not a release with these corrections |
| `MAINNET_CANDIDATE` | All checks passed, with such a release |

A `MAINNET_CANDIDATE` would still need an independent review; `independentReview` in the result says that there was `none`.
The script proves nothing itself.
It fails if a claim or test that [contracts.json](contracts.json) names is gone, but whether these are the right ones is for a person to judge.

## What may be built with it today

| Contracts | Responsible today | Why |
|---|---|---|
| Finite protocols of a few known parties, on ETH, without calls to other contracts: escrow, treasury, coordination, sale | On a test network, or with money that may be lost | Proved accounting, tests on the exact bytecode, and agreement with a second implementation |
| The same with ERC-20 tokens, or accounts in a `Map` | For research and tests | The token is assumed to behave, and most facts about a whole `Map` are outside the proofs. The token vault is tested, and was not assessed here |
| With companions in Solidity, or calls to other contracts | For research | What the other contract does is assumed |
| With prices from outside, upgrades, signatures, or a claim to follow an ERC | No | Not supported, or nothing was tested |
| Anything that holds real assets on mainnet | **No** | The points below |

## Before mainnet

These block it, in this order.

1. An independent review of the compiler after the verifier, and of the contract itself. The step from verified program to Solidity is tested, not proved.
2. A release with these corrections, so that reports name the compiler.
3. Wider evidence for the compiler. 17 programs are compared with the interpreter, all written by people who know the compiler. The verifier has been wrong [before](../compiler-correctness.md#9-has-the-verifier-been-wrong), and people found that, not tests.
4. For each contract: a decision on absent parties and refused payments, a long run on a test network, and a plan for what to do if something is wrong. A contract cannot be changed.

## Open questions

1. Do programs that nobody wrote for a test also agree with the interpreter? A generator of well-typed programs would say.
2. Can a validator, proved in Lean, check each output of the lowering? See below.
3. Can Z3's answers be checked by something else, with certificates or a second solver?
4. Can the compiler warn if money stays when two parties are absent?
5. Can the refusal by one recipient be kept from blocking others, without a hand-written pull payment?

### Lean

The [Lean development](../formal/README.md) already has the theorems that were considered here: bounded arithmetic, preservation of types, selection by `match`, and a compiler that preserves expressions.
They are about a model, and not about `reachc`.
One more theorem about the model would not change what is known about a deployed contract, so none was added.
What would is [obligation 1](../formal/open-obligations.md#next), an exporter from `Reach.Verum.Syntax`, and then a validator for the lowering of pure functions.
That is separate work, because it touches the compiler.

## Commands for a reviewer

```sh
make -C hs expand hs-build            # then put reachc and verum-interp in PATH
scripts/check-goldens.py              # all golden and unit tests; needs Docker
scripts/check-mainnet-readiness.py --self-test
scripts/check-mainnet-readiness.py out    # out/readiness.json
scripts/check-verum-playground.sh
scripts/check-verum-differential.sh --self-test
scripts/check-verum-differential.sh
scripts/check-verum-regressions.py
scripts/check-verum-guards.py
scripts/check-verum-smartbugs.py
scripts/check-verified-examples.sh
scripts/check-verum-lean.sh           # needs elan
```

To see the defects, run the tests of `Test_Artifacts.hs` with the `hs/src` of `9f35ada`.
