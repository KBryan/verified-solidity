# Feature: `verum-hunt`, finding bugs in deployed contracts with proved models

## Feature Description
`verum-hunt` looks for bugs in a contract that is already deployed, whoever wrote it and in whatever language.
A person or an agent writes what the contract *should* do as a Verum program, the **model**.
The compiler proves the model's claims, or refuses it.
The tool then copies the deployed contract from its chain to a local EVM, makes the same random calls on both, and reports the first call after which they differ.

```text
model.verum ──> reachc --sol ──> proved contract ──┐
                                                   ├─ same calls, local EVM ─> compare ─> report, shortest case
address + block ──> read-only relay ──> local fork ┘
```

A difference is a **candidate**: the deployed contract is wrong, or the model is.
A person decides which.

The tool never sends a transaction, holds no key, and works on one named target at a time.

## User Story
As a developer or security team responsible for a deployed contract
I want to compare it with a proved model of what it should do
So that I find a call that takes money it should not, and fix it, before a thief finds it

## Problem Statement
Verum protects contracts that are written in Verum.
Nearly all the money at risk is in contracts that are not, and agents now find and exploit bugs in those.
[EVMbench](https://arxiv.org/abs/2603.04915) reports agents that detect up to 45.6% of its vulnerabilities and exploit up to 72.2% of a curated subset.
[A re-evaluation](https://arxiv.org/abs/2603.10795) disputes how far those figures carry over to real incidents.

Two facts limit what can be built here:

- **Verum cannot read other contracts.** The compiler verifies `.verum` and `.rsh` source. It has no frontend for Solidity or bytecode, and `remote` treats another contract's answers as unknown.
- **"Correct all the time" is not something this tool can deliver.** It runs a finite number of calls, against a model that a person wrote. It finds bugs; it cannot show that there are none. No output may suggest otherwise, because a false "safe" on a live contract does more harm than no tool.

What Verum adds to a fuzzer is the *oracle*.
A fuzzer needs somebody to say what is wrong.
A proved model says it for every call, and its own arithmetic, balances and stated properties have been checked.

## Solution Statement
Reuse what the repository does to test its own compiler.
`examples/verum/foundry-test/test/Differential.t.sol` already runs each emitted contract against hand-written Solidity, and compares acceptance, answers, payments and balances.
`verum-hunt` makes the other side a contract on a fork.

### What was tried first
On 2026-12-27, in a scratch directory, with the code in this repository and forge 1.10.1:

- The model was `examples/verum/10-multisig-treasury/index.verum`, unchanged (87 theorems proved).
- The targets were `Bad.sol` and `Good.sol` of `research/verum/evidence/solidity-tools/contracts/10-multisig-treasury`. In `Bad` an owner can approve their own payment, which is theft. Slither misses it, and SMTChecker finds it only if the property is written.
- Both were deployed to a local Anvil chain and attacked through a fork, by address. The adapter did not mention the bug.

| Target | First run | With "approve when nothing is proposed" left out |
|---|---|---|
| `Bad` | differs: only the model accepts `approve` | **differs: only the target accepts `approve`**, which is the bug |
| `Good` | differs: only the model accepts `approve` | agrees, in 2,000 sequences of 16 calls |

What this changes in the design:

1. The mechanism works, in under two seconds a run.
2. **A harmless difference hid the real bug.** The model accepts an approval when nothing is proposed, and does nothing. The tool must be able to accept a difference, with a reason, and go on. What is accepted must be narrow and must be in the report.
3. It says nothing yet about bugs that nobody knows of. The model was written for the same design, and the mistake was known.

### What it can find, and what it cannot

| Can show as a difference | Cannot |
|---|---|
| A missing or wrong rule on who may call | A rule that the model gets wrong in the same way |
| Wrong amounts, rounding, or a payment to the wrong account | Leaked secrets, weak randomness, front-running |
| Reentrancy, compared with the same calls one after another | Bugs that need other protocols, such as oracle manipulation or flash loans |
| Money that cannot be withdrawn, if the model can | Stolen keys and compromised frontends |
| A function that the model does not have (listed, not tested) | Anything outside the calls that were made |

## Relevant Files
Use these files to implement the feature:

- `README.md`, `AGENTS.md`, `manifest.yml`: navigation, commands and environment variables to extend.
- `examples/verum/foundry-test/test/Differential.t.sol`, `Scenarios.sol`: `both`, `run`, `amount`, `payment`, and the rule that every function must be accepted once. The base contract follows them.
- `examples/verum/foundry-test/test/Playground.t.sol`: the small `Vm` interface. The repository does not use `forge-std`.
- `scripts/verum-differential.py`: statuses, exit codes, how sequences are shortened, and `--self-test`.
- `scripts/verum-testnet.sh`: how a secret RPC URL is read, redacted and kept out of Foundry's cache.
- `scripts/check-verum-testnet.sh`: Anvil as a stand-in for a public chain, which CI needs.
- `research/verum/evidence/solidity-tools/contracts/`: thirteen `Bad.sol`/`Good.sol` pairs, the first benchmark.
- `research/verum/evidence/smartbugs/`: `PROTOCOL.md`, and ports of contracts that others chose, for the second.
- `examples/verum/*/index.verum`: the models for the first benchmark.
- `docs/src/guide/verum-guarantees/index.md`: what a proof means. The new guide must agree with it.
- `.github/workflows/ci.yml`: the job "Verum semantics, corrections and attacks".

No file in `hs/` changes, so none of the high-risk paths is touched.

### New Files
- `scripts/verum-hunt.py`: the tool, in Python with the standard library only, like the other drivers.
- `scripts/check-verum-hunt.sh`: end-to-end tests on local chains.
- `examples/verum-hunt/Hunt.sol`: the base contract of an adapter.
- `examples/verum-hunt/README.md`: the worked targets.
- `examples/verum-hunt/<target>/hunt.json` and `Adapter.sol`: one directory for each target.
- `research/verum/evidence/hunt/PROTOCOL.md`, `README.md`, `results.json`: what was found, missed and falsely reported.
- `docs/src/guide/verum-hunt/index.md`: the guide.

## Contract
**Risk**: R3 — a security boundary.
The worst consequences are a report that people read as "safe" before money is stolen, and an undisclosed bug in a live contract that leaks.
The repository rates the paths touched Medium (command-line tools) and Low (examples, docs); this plan raises that.

### Interface

```text
verum-hunt.py check  hunt.json            is the hunt complete and allowed to run? makes no calls on the target
verum-hunt.py run    hunt.json OUT        compare; writes OUT/report.json and OUT/case.json
verum-hunt.py replay OUT/case.json        make the calls of one case again
verum-hunt.py --self-test
```

`hunt.json`:

| Field | Meaning |
|---|---|
| `target` | `chainId`, `address`, `block`. The block is a number, never `latest` |
| `authority` | `fixture` (chain 31337 only), `own`, `programme` or `historical`; the last two need a `url` |
| `disclosure` | whom to tell about a finding; required for `own` and `programme` |
| `model`, `adapter` | paths of the `.verum` program and the Solidity adapter |
| `functions` | every selector of the target: `compared`, `view`, or `{ "ignored": "reason" }` |
| `accepted` | differences that are not bugs: function, kind and reason |
| `assumptions` | anything else a reader must know, such as a selector list that may be incomplete |

The RPC URL is a secret, and comes only from `VERUM_HUNT_RPC_URL`.

| Status | Meaning | Exit |
|---|---|---|
| `no-difference-found` | every compared function was accepted at least once, and nothing differed | 0 |
| `difference` | a call did something else on the target | 1 |
| `wrong-use` | `hunt.json` is incomplete or refused | 2 |
| `model-rejected` | the compiler did not verify the model | 3 |
| `cannot-attach` | the model does not match the target's state at that block | 3 |
| `not-covered` | a compared function was never accepted | 3 |
| `infrastructure` | a tool, the RPC or a result is missing | 3 |

**Invariants**:
- **I1. Nothing is sent.** No request that could change a chain reaches the RPC, whatever the adapter does with the URL it is given.
- **I2. No false reassurance.** Exit 0 needs a comparison that happened, for every compared function. The report and the terminal then say "This is not proof that the contract is safe", with the numbers of calls and of functions not compared. The words "safe", "secure" and "verified" are never used of the target.
- **I3. Nothing is left out silently.** Each selector found in the target's code is compared, a view, or ignored with a reason, and the report lists all three. So are accepted differences, with how often each occurred, and calls that the adapter skipped.
- **I4. A finding can be repeated.** `case.json` has the chain, block, code hash and calls, and `replay` shows the same difference or says that it does not.
- **I5. A report is about one contract at one block.** It records the hash of the code, and of the implementation behind a proxy.
- **I6. Findings stay private.** Output is readable only by its owner. CI runs only fixtures.
- **I7. The model is proved in the same run.** An existing `verify.json` is never taken as evidence.

**Refusals**, all before the first request to the RPC unless noted:
- `authority` missing, or `programme`/`historical` without a URL.
- `block` is missing or `latest`.
- `authority: fixture` on any chain but 31337.
- `OUT` inside a git work tree, unless the hunt is `fixture` or `historical`.
- A model that is not verified, or that is not only Verum (`--verum-only`), or a compiler older than 0.1.16.
- An `accepted` entry without a function, a kind and a reason, or that matches every function.
- After reading the target: no code at the address; a chain that is not `chainId`; a selector that is not in `functions`; code that delegates to an address that the tool cannot find, unless `assumptions` says so.

`authority` is a statement by the user.
The tool records it, and cannot check it.
It prevents accidents, not abuse.

**Failure behaviour**: if the RPC times out, a tool fails, or the process stops, there is no `no-difference-found`.
`report.json` is written to a temporary name and renamed last, so an incomplete run leaves no report.
A difference found before a failure is still written, as `case.json`.

**Counterexample to design against**: the target's code is upgraded, somebody repeats the hunt with the old block, and reads exit 0 as being about the new code.
The report names the block and code hash in its first line, and `check` warns if the current code differs.

**Simpler alternatives rejected**:
- *Add Slither or a fuzzer to CI.* Worth using too, and the guide says so. But this repository measured Slither to miss the mistakes in all twelve pairs that compile, and a fuzzer needs an oracle.
- *A prompt that asks an agent to find bugs.* It has no oracle, so its false reports cost people's time. An agent can write the model and the adapter here, and the comparison does not depend on its judgment.
- *Verify Solidity or bytecode in the compiler.* It is the stronger answer, and a new verifier: another frontend, a memory model, and changes to `Verify/`. This plan does not exclude it.
- *`forge test` with `--fork-url`, without a tool.* That was the experiment. It does not give I1, I3, I5 or I6.
- *A mapping in JSON instead of a Solidity adapter.* Payments, commitments and tokens need code, and the repository has this pattern.

## Implementation Plan
### Phase 1: Foundation
The base contract, the checks on `hunt.json`, the read-only relay, and one fixture that runs from end to end on Anvil.
All refusals are here: none is left for later.

### Phase 2: Core Implementation
Shortening and replay, accepted differences, reentrancy, and attaching to a contract that is already in use.

### Phase 3: Integration
Two benchmarks, with their misses and false alarms recorded, then the guide.

## Step by Step Tasks
IMPORTANT: Execute every step in order, top to bottom.

### 1. Base contract
- Use compiler 0.1.16 or later. Before PR #182, the verifier could prove false claims about programs that wait for a time, so `check` refuses an older compiler.
- Write `examples/verum-hunt/Hunt.sol`, following `Differential.t.sol`. An adapter gives `attach()`, which deploys the model to match the target, and `act(uint256 word)`, which makes one call on both.
- A sequence is a list of words, so that it can be saved, shortened and made again without a random generator.
- Compare: accepted or refused; the answer, if the adapter asks; the ether and tokens that each watched account received; what each contract holds; and the views that the adapter names.
- `attach()` must compare the starting views and balances. If they differ, the status is `cannot-attach`.
- Count accepted calls for each function, skipped calls, and which privileged accounts a sequence used. A theft that needs the owner is not the same finding as one that a stranger can do.

### 2. The tool and its refusals
- Write `check` and `run`, with every refusal in the contract.
- Generate `foundry.toml` in a private directory, with `ffi = false` and read access to `./out` only. Unset `FOUNDRY_*` and `DAPP_*`, and pass on only the environment variables that are needed.
- Compile the model with `reachc --sol --verum-only`.
- Find selectors with `cast selectors`, on the implementation if there is a proxy (EIP-1967 slot or EIP-1167 code). This is a heuristic, so the report calls the list "selectors found".

### 3. The read-only relay
- Foundry gets the URL of a small relay on `127.0.0.1`, and never the real one. So the real URL is in no log, cache or trace.
- The relay passes on a fixed list of read methods, such as `eth_chainId`, `eth_getBlockByNumber`, `eth_getBalance`, `eth_getCode`, `eth_getStorageAt` and `eth_getTransactionCount`. It refuses everything else, including one bad method in a batch, and logs its name.
- Settle the list by observing what the pinned Foundry asks for. Do not begin with a list of what to refuse.
- An adapter can still name another URL itself. Adapters are code that the user runs, and the guide says to read them first.

### 4. First fixture, and CI
- Add `examples/verum-hunt/10-multisig-treasury`, with `Bad` and `Good` as targets.
- Write `scripts/check-verum-hunt.sh`, which starts Anvil, deploys both, and expects `difference` and `no-difference-found`.
- Add the negative cases for the refusals, and `--self-test`.
- Run it in the CI job "Verum semantics, corrections and attacks". CI contacts no public chain.

### 5. Shorten, replay and accept
- Remove words from a sequence while it still gives the same kind of difference in the same function, as `verum-differential.py` does.
- Write `case.json` and `replay`. A replay checks the code hash first.
- For an accepted difference, undo the call on both sides, count it, and go on with the sequence. If a function differs only in accepted ways and is never accepted by both, it is `not-covered`.
- Test with the multisig: once "approve when nothing is proposed" is accepted, the theft must still be found.

### 6. Reentrancy
- Add an account with code that makes one planned call when it is paid.
- On the target, the call happens inside the payment. On the model, make it after the step, and only if the target accepted it.
- So the question is whether reentering gave more than the same calls one after another. A contract that allows reentrancy and handles it correctly agrees.
- Test with the textbook bug in `solidity-tools/contracts/control`, and a corrected twin.

### 7. First benchmark: the thirteen pairs
- Write `PROTOCOL.md` first: what counts as found, as missed, and as a false alarm.
- Expected to differ, because the contract does something wrong: 03, 04, 06, 08, 09, 10 and 12.
- Expected not to: 02, 07, 11 and the merchant treasury, where Solidity 0.8 reverts, and 05, where the mistake is a leaked secret. 01 does not compile.
- Record every accepted difference that `Good` needed. That count is the cost of using the tool.

### 8. Contracts that are already in use
- Attach a model to a target that holds money from earlier users. New accounts make the calls, and the model starts with the sum that others hold, as one number.
- Support one ERC-20 token. The adapter names an account to take tokens from on the fork. Tokens with a fee on transfer, or that rebase, give `cannot-attach`.
- Fixture: a token vault with deposits, behind an EIP-1967 proxy, with a planted bug in the implementation. Use `examples/verum/13-token-vault` as the starting point of the model.

### 9. Second benchmark: contracts that others chose
- Extend `PROTOCOL.md` before looking at results: which SmartBugs contracts are targets, and which outcome is expected for each. The ports in `research/verum/evidence/smartbugs/ports` that verify are the models.
- Fetch the dataset at the commit that its README pins. Do not copy it here, because of its licences.
- Then one incident on a public chain that is over and has been published, at the block before it, with `authority: historical`. This needs an archive RPC, and a person to choose the incident; see [Notes](#notes).
- Write the model from the documentation of the contract, and record who wrote it, how long it took, and whether they knew the bug.
- Publish all misses.

### 10. Guide
- Write `docs/src/guide/verum-hunt/index.md`: a first hunt on the fixture, how to write a model from what a contract should do and not from its code, how to read a difference, and what the tool cannot find.
- Include what to do with a finding: repeat it, check the model first, tell the contact in `disclosure` privately, do not test on the public chain, and publish only after a fix. Say that the RPC provider can see which contract is being read.
- Add the commands to `AGENTS.md` and `manifest.yml`, `VERUM_HUNT_RPC_URL` to the environment variables, and an entry to the changelog.
- Link to it from the Verum guide, the guarantees page and `README.md`.

### 11. Run the Validation Commands
- Run all of them, and seek an independent review of steps 2 and 3, as R3 requires.

## Testing Strategy
### Unit Tests
`verum-hunt.py --self-test`, without a chain: reading `hunt.json`, each refusal, matching accepted differences, shortening, the relay's list and batches, and the wording of the report.

### Integration Tests
`scripts/check-verum-hunt.sh` on Anvil: the multisig pair, reentrancy, the vault behind a proxy, and replay.

### Negative Cases

| Contract | Try | Must happen |
|---|---|---|
| I1 | An adapter calls `eth_sendRawTransaction` with a valid signed transaction, alone and inside a batch, on the URL it is given | The relay refuses, and Anvil's block number and the sender's nonce do not change |
| I1 | Run with `AA_DEPLOYER_KEY` set | No child process has it |
| I2 | An adapter that makes no calls, and one whose calls are all refused | `not-covered`, exit 3 |
| I2 | Stop Anvil during a run | `infrastructure`, and no `report.json` |
| I2 | A run without a difference | The sentence about proof is there, and "safe" is not said of the target |
| I3 | A target with one more function than `functions` lists | Refused, naming the selector |
| I3 | Accept the harmless multisig difference | The theft is still found, and the accepted one is counted |
| I4 | Replay a case against `Good` | Refused, because the code hash differs |
| I5 | Upgrade the implementation, and run at the new block | Another code hash in the report |
| I6 | `OUT` inside this repository, with `authority: own` | Refused, and nothing written |
| I6 | Any run | `OUT` has mode 700 |
| I6 | An RPC URL with a token in it, in a failing run | The token is in no output, and nowhere in `OUT` |
| I7 | A model that does not verify, beside an old `verify.json` that says it does | `model-rejected` |
| Refusals | Each entry in the list above | Exit 2 or 3, and the relay saw no request where the contract says so |

### Edge Cases
- The target refuses every call because it is paused at that block.
- A target that destroys itself, or that sends ether to a contract that refuses it.
- An answer that is shorter than expected, or none.
- Calls just before and at a deadline, with block number and time moved together.
- Amounts of 0, 1, the balance, one more than the balance, and `UInt.max`.
- Code that uses opcodes later than `paris`: the target runs with the EVM version of its chain, although the model is compiled for `paris`.
- An RPC that has no state for an old block: `infrastructure`, with a message about archive nodes.

## Acceptance Criteria
1. `check` and `run` refuse everything under **Refusals**, each with a test.
2. With a signed transaction sent through the relay, alone or in a batch, the chain does not change (I1).
3. On the multisig, `Bad` gives `difference`, with a shortest case that `replay` repeats, and `Good` gives `no-difference-found`. The adapter does not mention the bug. Until ticket 2, the adapter leaves out the one harmless difference, and the report counts it as skipped.
4. Accepting the harmless difference does not hide the theft, and the report lists what was accepted and how often (I3).
5. All seven pairs that are expected to differ do so, and no `Good.sol` has a difference that is not accepted with a reason. A pair that fails either is recorded in `results.json`, and this criterion is then not met.
6. The reentrancy control is found, and its corrected twin agrees.
7. The planted bug in the vault that already has deposits, behind a proxy, is found by an account that is not privileged.
8. The second benchmark is recorded against a protocol that was committed first, with every miss and false alarm.
9. No RPC URL, key or finding about a live contract is in the repository, in CI's logs, or in a file that others can read (I6).
10. The guide says what the tool cannot find and how to report a finding. No text says that a target is safe.
11. No file in `hs/` changes, and the existing checks pass.

## Validation Commands
Execute every command to validate the feature works correctly with zero regressions.

```bash
python3 scripts/verum-hunt.py --self-test
scripts/check-verum-hunt.sh                      # fixtures on local chains; needs forge, anvil, z3, solc, reachc
scripts/check-verum-playground.sh                # the models still verify
python3 scripts/check-verum-smartbugs.py
scripts/check-verum-differential.sh --self-test
make sh-lint
python3 scripts/check-help-links.py
git diff --exit-code main -- hs/                 # criterion 11
cd hs && make expand && make hs-build
scripts/check-goldens.py                         # from the repository root; needs Docker
```

## Work Breakdown
**Complexity**: L — 11 steps, seven kinds of new file, two rated areas (command-line tools; examples and docs), and an external integration (RPC of a public chain).
**Recommended tickets**: 6
**Project**: Verum Hunt (GitHub milestone; tickets 1-6 are issues #188-#193)

| # | Title | Type | Scope | Domain | Priority | Depends On | AC |
|---|---|---|---|---|---|---|---|
| 1 | Compare a deployed contract with a proved Verum model on a read-only fork | feature | Steps 1-4: the tool, all refusals, the relay, the multisig fixture, CI | solidity | 1 | — | 1, 2, 3 (without the shortest case), 9, 11 |
| 2 | Shorten and replay a difference, and accept harmless ones with a reason | feature | Step 5: `case.json`, `replay`, `accepted` | python | 1 | 1 | 3, 4 |
| 3 | Find reentrancy by comparing with the same calls in sequence | feature | Step 6: the account that calls back, and its fixtures | solidity | 2 | 1 | 6 |
| 4 | Measure `verum-hunt` on the thirteen Solidity pairs | chore | Step 7: protocol, adapters, results | solidity | 2 | 2 | 5 |
| 5 | Attach a model to a contract that already holds users' money | feature | Step 8: earlier deposits, tokens, proxies | solidity | 2 | 2 | 7 |
| 6 | Measure `verum-hunt` on contracts that others chose, and publish the guide | feature | Steps 9-10: second benchmark, guide, navigation, changelog | docs | 2 | 3, 4, 5 | 8, 10 |

Step 11 applies to each ticket.

## Notes
**Decided by the user on 2026-12-27**
1. *May `authority` be `programme` for contracts of others?* Yes, for contracts with a published bug bounty or security policy, which the URL names. Reading public state and running it locally touches nobody's contract, but what happens to a finding matters, and a programme says so.
2. *Is a tool for one target at a time right?* Yes. A scanner over many contracts would need a model for each, would produce findings faster than people can report them, and is what a thief would want.

**Still to decide, before ticket 6**
3. *Which published incident?* It needs a public post-mortem, one main contract and at most one token. The tool does not cover attacks across protocols.

**Before anybody relies on it**
- The verifier has been wrong several times in December 2026, so a model's proof is strong evidence and not certainty. The comparison helps in both directions: a wrong model shows up as a difference too.
- If the second benchmark finds little, say so, and stop before ticket 6's guide recommends the tool to anyone.

**The largest risk is the model.**
Somebody who copies the deployed code into Verum copies its bug, and the two agree.
The guide must say to write the model from the documentation and from what users are promised.

**Protecting users takes more than this.**
It is one layer, beside an independent audit, a bug bounty, limits on withdrawals, a pause, monitoring, and careful handling of keys.

**Later, not in this plan**
- Repeating a hunt when a contract is upgraded, for owners who ask for it.
- Agents that write models, measured as in `research/verum/evidence/agent-repair`. Paid runs need approval.
- Several contracts in one model, for bugs between protocols.
- Proving properties of Solidity or bytecode directly.

No new library is needed.
CI pins Foundry 1.11.0, and the experiment used 1.10.1.
