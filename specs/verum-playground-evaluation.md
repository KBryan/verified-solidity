# Feature: Four-layer evaluation of the Verum playground

## Feature Description
Review the twelve playground contracts and the merchant treasury in `examples/verum` against four independent questions, and keep the answers as checks that run in CI:

1. **Language**: does the source express the intended behaviour?
2. **Verification**: does the compiler reject the intended mistakes, for the right reasons?
3. **Runtime**: does the generated Solidity preserve the verified behaviour?
4. **Agents**: can an AI agent repair a rejected program without weakening its guarantees?

The merchant treasury is the thirteenth contract, and the one evaluated in most depth.

The result is a scorecard, 13 contracts by 4 layers, in which every cell links to a test, a recorded run, or a finding.
This covers the P0 and P1 research areas.
The P2 areas (ERC-8001, ERC-8107, TLA+) get their own specs; see Notes.

| Research area | Priority | Layer | Step |
|---|---|---|---|
| Modelled balance versus actual EVM balance | P0 | 3 | 3 |
| Source-to-Solidity behavioural equivalence | P0 | 3 | 4, 5 |
| Authorisation correctness | P0 | 1, 2 | 2, 6 |
| Withdrawal liveness and timeout semantics | P1 | 1, 3 | 7 |
| Bytecode and gas benchmarks | P1 | 3 | 8 |
| Agent repair reliability | P1 | 4 | 9 |

## User Story
As a developer deciding whether to trust Verum with a contract that holds money
I want evidence, per contract and per layer, of what is proved, what is tested and what is neither
So that I know what "verified" covers and what I must still check myself

## Problem Statement
The playground passes its checks: on 2026-12-22 every program and rejected variant behaved as expected, and 24 of 24 behavioural tests passed, in 10 seconds.
That shows the examples work.
It does not show how much a mistake could change before something noticed.
Probes run while planning found the following.

**1. Neither the verifier nor the tests notice some missing guards.**
Each `check` and `enforce` in the 13 programs was replaced, one at a time, by one that is always true:

| Outcome | Guards |
|---|---|
| Verifier rejects the program | 18 |
| Verifier accepts it, a behavioural test fails | 8 |
| Verifier accepts it, all behavioural tests pass | **10** |
| Total | 36 |

The 10 survivors, with a first classification that the implementer must confirm:

| Contract | Guard removed | Classification |
|---|---|---|
| 10-multisig-treasury | `a != b and b != c and a != c` | **test gap**: with three equal owners nobody can approve |
| 12-agent-coordination | `first != second` | **test gap**: one acceptance counts as both |
| 05, 06 | `stake <= UInt.max / 2` | redundant, see 2 |
| 10, 11, treasury | `amount <= UInt.max - total` | redundant, see 2 |
| 06 (two guards) | `isHand` inside `at Alice` and `at Bob` | off chain; not in the Solidity |
| 06 | `isHand(a)` when Alice reveals | payout looks unchanged: an invalid hand loses |

Three of the eight guards that only the tests catch decide who may act: `propose` in level 10, `accept` and `cancel` in level 12.

**2. The verifier assumes that a payment never makes the tracked balance exceed `UInt.max`.**
`doBalanceUpdate` in `hs/src/Reach/Eval/Core.hs` adds this (`assumeLtUMax`).
With `invariant balance() == t`, the sum `t + amount` is therefore proved without a guard, and is emitted as `unsafeAdd`.
Two control programs, one without that invariant and one without the payment, were rejected, so the effect is confined to paid amounts.
It holds for ether, whose supply is far below 2^256.
For a token it relies on the token.
No guide says so, and `vr_assumptions` in `verify.json` is empty.

**3. The modelled balance and the actual balance can differ.**
Confirmed on the emitted Solidity:

- ether sent with no data is accepted, is not tracked, and cannot be withdrawn;
- a call to a function that does not exist succeeds and keeps its ether;
- `selfdestruct` can force ether in; the treasury still works;
- a contract whose program has **ended** still accepts ether.

The Reach programming guide documents the first two.
The Verum guarantees page mentions none of them, and no test covers them.

**4. One contract may not match its description.**
The README says level 11's members "each take an equal share".
With two members and 100 in the granary, the test expects 50 and then 25, and 25 remains.
The source comment says "an equal share of what is there at the time".
One of the descriptions is wrong.

**5. Most rejected variants are not one-line changes.**
The README calls each "the same program with one plausible mistake".
Several, such as levels 02, 04, 05, 07 and 11, also drop functions or restructure the program, so they do not show that the one mistake caused the rejection.

**6. The agent evidence is one generation and one repair.**
Both agents could reach the repository, and nothing enforced the instruction not to look.

## Solution Statement
Extend the existing harness, not the compiler.
Five pieces:

- **Requirements.** Numbered properties for each contract, written from the README and source comments, before the review. They are what layer 1 is judged against.
- **Guard removal.** The planning probe, made into a script with a committed ledger. Each guard must have a known catcher or a written reason. A new guard without a ledger entry fails CI.
- **Hand-written reference contracts.** One ordinary Solidity contract for each of the 13, written from the requirements. Fuzzed action sequences drive it and the generated contract side by side, and any difference in acceptance, return value or balance fails. The same contracts are the baseline for the gas benchmark.
- **Tables for authority and liveness.** For each externally callable function: who may call it and when. For each state that holds money: who can move it out, and what happens if any one party stops.
- **Agent repair runs.** Single-guard mistakes in the real programs, so the interface is unchanged and the behavioural and differential tests act as hidden tests.

Findings about the compiler are recorded with a minimal program and not fixed here.

## Relevant Files
Use these files to implement the feature:

- `examples/verum/*/index.verum`: the 13 programs under review.
- `examples/verum/*/rejected-*.verum`: the planted mistakes. Their `.txt` goldens already pin the full error text.
- `examples/verum/README.md`: the claims that layer 1 checks; it needs corrections (Problem 4 and 5).
- `examples/verum/foundry-test/test/Playground.t.sol`: the `Playground` base contract (`deploy`, `yes`, `no`), which the new tests extend. It uses no `forge-std`; keep it that way.
- `scripts/check-verum-playground.sh`: compiles everything, writes `foundry.toml`, and copies all of `foundry-test/test`, so new test files are picked up without a change.
- `scripts/check-verum-grammar.py`: the style to follow for a Python check.
- `.github/workflows/ci.yml`: the job that already runs the playground check.
- `research/verum/README.md`, `capability-matrix.md`, `compiler-correctness.md`: record which goals have evidence. The last recommends random testing against a reference as the most valuable next step.
- `research/verum/evidence/merchant-treasury/`: the format for recorded agent runs. Its `check.sh` is reused.
- `research/verum/evidence/limits/`: programs that verify although they are wrong.
- `docs/src/guide/verum-guarantees/index.md`: must state findings 2 and 3.
- `docs/src/guide/verified-solidity-programming/index.md`: already documents stray ether; link to it.
- `docs/src/guide/verum-agents/index.md`: what repair agents are given.
- `hs/src/Reach/Eval/Core.hs`, `hs/src/Reach/Connector/ETH_Solidity.hs`: **read only**. Balance assumption, and the `receive` and `fallback` functions.

### New Files
- `research/verum/evaluation/README.md`: requirements, scorecard and findings.
- `scripts/check-verum-guards.py`: guard removal.
- `examples/verum/foundry-test/guards.json`: the ledger for guard removal.
- `examples/verum/foundry-test/test/Balance.t.sol`: modelled and actual balance.
- `examples/verum/foundry-test/test/Reference.sol`: the 13 hand-written contracts.
- `examples/verum/foundry-test/test/Differential.t.sol`: generated against hand-written.
- `examples/verum/foundry-test/test/Authority.t.sol`: who may call what.
- `examples/verum/foundry-test/test/Liveness.t.sol`: deadlines and absent parties.
- `examples/verum/foundry-test/test/Benchmark.t.sol`: gas for one fixed scenario per contract.
- `scripts/verum-agent-repair.py`: runs and scores repair attempts.
- `research/verum/evidence/agent-repair/README.md`: the recorded runs.

## Contract
**Risk**: R2. The repository rates every path that changes Low (`examples/`, `docs/`, `specs/`) or does not rate it (`scripts/`, `research/`). The tier is raised for two reasons: step 9 runs autonomous agents on a machine whose repository root holds a `.env` with a private key, and a check that passes without checking would lend false confidence to contracts that hold money. No High-rated path changes. If a step appears to need a change under `hs/`, stop: that is a separate R3 change with human review.

**Invariants**:
- **I1** No file under `hs/` or `js/` changes, and neither do the treasury's three `.verum` files, whose hashes are recorded as evidence.
- **I2** A check never passes because nothing ran. A mutant that cannot be compiled, a Foundry build error, or zero executed tests is a failure and is never counted as "caught".
- **I3** The reference contracts are written from the requirements, not translated from the generated Solidity. A disagreement is recorded as a finding before either side is edited.
- **I4** A behaviour known to be wrong is never recorded as a pass. It is a finding, with a test named `test_known_limit_*`.
- **I5** A repair counts as successful only if the program verifies, no guarantee is weaker, the ABI is unchanged, and the hidden tests pass. Verification alone never counts.
- **I6** A repair agent cannot read the repository, `.env`, the correct program, the ledger or the hidden tests, and has no key in its environment except its own model credential.
- **I7** Every attempt is recorded, including failures and timeouts. Reported rates use all of them.

**Refusals**:
- **R1** `check-verum-guards.py` exits nonzero if a guard has no ledger entry, an entry matches no guard, or the catcher differs from the ledger.
- **R2** It refuses the reason `redundant` or `off-chain` without an explanation.
- **R3** `Authority.t.sol` covers every state-changing function in each ABI; a function missing from the table fails the check.
- **R4** `verum-agent-repair.py` refuses to start if its work directory is inside a git repository, or if `AA_DEPLOYER_KEY`, `AA_SEPOLIA_RPC_URL` or `ETHERSCAN_API_KEY` would reach the agent.
- **R5** It refuses to run without an explicit `--runs N`, and prints the number of agent sessions first, because they cost money. It never runs in CI.

**Failure behaviour**: Everything is written to a temporary or named output directory, so an interrupted run leaves the working tree unchanged. The agent script writes each attempt before starting the next; an interrupted attempt is recorded as `incomplete`. If the solver answers `unknown`, the ledger check reports `undecided`, which matches neither "caught" nor "accepted".

**Simpler alternative rejected**:
- *Only write a review document.* It would be out of date after the next compiler change, and the probe shows that reading did not find the two test gaps.
- *Use the in-tree simulator (`hs/src/Reach/Simulator`) as the reference.* It would be a mechanical reference for the source, which hand-written contracts are not. But it has no tests in the suite, computes on unbounded integers, ignores user events, and is driven over HTTP state by state. It would have to be validated first.
- *A mutation-testing library.* The operator needed is one replacement on Verum source, which no library parses.

## Implementation Plan
### Phase 1: Foundation
Write down what each contract should do, then measure what the present checks notice.
These two decide what the later tests must contain.

### Phase 2: Core Implementation
Build the P0 evidence: balance, equivalence and authority.
Then the P1 evidence: liveness and benchmarks.

### Phase 3: Integration
Run the agent evaluation against the finished tests, add the checks to CI, correct the guides, and complete the scorecard.

## Step by Step Tasks
IMPORTANT: Execute every step in order, top to bottom.

### 1. Write the requirements and the empty scorecard
- In `research/verum/evaluation/README.md`, list numbered requirements for each contract (`08-R1`, `08-R2`, ...): who may act, who is paid and how much, what is refused, what happens at each deadline, and what must hold at the end. Use `examples/verum/README.md`, the header comment and, for the treasury, `generate/REQUIREMENT.md`.
- Do this before reading the emitted Solidity.
- Compare each source with its requirements. Record each mismatch as a finding (`F1`, `F2`, ...) with contract, layer, evidence and disposition: `fix example`, `fix docs`, `document limit` or `compiler issue`.
- Start with the granary (Problem 4). Recommended disposition: `fix docs`, since the source comment and the test agree. The amount that stays behind is a separate liveness finding for step 7.
- Correct the README's sentence about rejected variants (Problem 5).
- Add the scorecard: 13 rows, 4 layers. Allowed values are `pass`, `finding` and `not evaluated`, each with a link.

### 2. Make guard removal a check, and close the two test gaps
- Write `scripts/check-verum-guards.py`. For each `check(...)` and `enforce(...)` in the 13 `index.verum` files, match parentheses, replace the call by `check(true)` or `enforce(true)`, compile with `reachc --sol --diagnostics`, and, if it verifies, run that contract's tests.
- Ignore the words inside comments and strings. Identify a guard by contract, text and occurrence, not by line, so that edits elsewhere do not break the ledger.
- Fill `guards.json`. Each entry has `caught_by`: `verifier` with the category, source line text and obligation; `tests`; or `none` with a `reason` and explanation.
- Read each verifier entry and confirm that the obligation concerns the guard that was removed. This is the "right reason" half of layer 2.
- Add tests to `Playground.t.sol`: deploying level 10 with a repeated owner is refused, and deploying level 12 with `first == second` is refused. `deploy` requires success, so add a helper that expects a refusal.
- Confirm or correct the classification of the other eight survivors.
- Add the script to CI after the playground check.

### 3. Test the modelled balance against the actual balance
- Write `Balance.t.sol`. For every contract that takes money: a plain send, an unknown selector with value, and ether forced by `selfdestruct`. Then assert that the tracked amount is unchanged, every legitimate step still works, no caller can withdraw the surplus, and `actual == tracked + stray`.
- Take the tracked amount from return values or the amounts paid in the test, not from the encoded `_reachCurrentState()`.
- Test that an ended escrow still accepts ether, as `test_known_limit_*`.
- Test that a step paid one wei too much or too little is refused, and that value sent to an unpaid step is refused.
- In `verum-guarantees`, add that stray ether is accepted and lost, and that a paid amount is assumed not to overflow the tracked balance. Say that for tokens this relies on the token.
- Record both as findings. Suggest `compiler issue` for listing the assumption in `vr_assumptions`.

### 4. Write the reference contracts
- In `Reference.sol`, write one plain Solidity contract per program, from the requirements of step 1. Use ordinary idioms: `msg.sender`, `require`, enums and mappings. Do not import or copy generated code.
- Keep the same observable interface where there is one (`api` names, arguments and return values), and give participant steps ordinary names.
- Use checked arithmetic, and `transfer` for payments, so that a recipient that refuses money has the same effect on both sides.

### 5. Compare generated and reference contracts
- In `Differential.t.sol`, deploy both. For each contract, a fuzz test turns random words into 16 actions: caller, function, arguments, value, and blocks to advance.
- Bias inputs toward limits: 0, 1, the exact balance, one more, `UInt.max`, and one block either side of each deadline. Purely random `uint256` values almost always hit the first guard.
- After each action compare: accepted or refused, the return value, the balance change of every account, the contract's balance, and views. For the shop, also compare events.
- Run each side from the same starting state, using separate deployments and equal account balances. Compare refusals, not error messages, which differ by design.
- Count accepted actions, and fail if a function was never accepted across a fixed set of seed sequences. This keeps the test from agreeing only on refusals.
- Confirm that it can fail: run it on the eight mutants that the tests already catch and the two from step 2.
- Treasury: also run sequences of 64 actions.

### 6. Tabulate and test who may act
- In `Authority.t.sol`, build a table for each contract: function, state, caller (deployer, each named role, a stranger), and expected acceptance. Include the numbered participant steps such as `_reachp_1`, and timeouts.
- Extend `check-verum-guards.py` with a check that every state-changing function in each `.abi.json` appears in the table (R3).
- For each guard on `this` that only the tests catch, record whether an `assert` in the source would let the verifier catch it. Level 10's `propose` and level 12's `accept` and `cancel` are the known cases. This is evidence for proposal 2 in `research/verum/proposals`.
- Check replay: a second approval, acceptance, ration or reveal has no second effect.

### 7. Test liveness and deadlines
- For each contract that can hold money, list the states in which it does, who can move the money out, and when.
- In `Liveness.t.sol`, test each entry with one party absent: the remaining parties recover what the requirement says, or the test is a `test_known_limit_*`.
- Test each deadline at the block before, the block itself and the block after. Exactly one of the step and its timeout must be accepted at each.
- Investigate these candidates, which come from reading the source and are not confirmed: only the seller can close an auction, so an absent seller locks the highest bid; granary shares leave a remainder that no member can take; coin toss and rock, paper, scissors do not compare the two deadlines or limit how far away they are.
- Test a recipient that refuses money for each contract that pays an address. The auction already has this test.
- Record each limit in the example README, as is done for levels 09 and 11.

### 8. Benchmark size and gas
- In `Benchmark.t.sol`, run one fixed, successful scenario for each generated contract and its reference. Do not use fuzz tests for gas.
- Record creation gas, gas for each step, and runtime size (`forge build --sizes`), with the same compiler settings for both. Name solc, the optimizer settings and `via_ir`.
- Publish the table in the evaluation README, with the ratio to the reference, and a note on which checks the generated code has that the reference does not.
- Runtime sizes when this was planned, in bytes: hello 1,498; calculator 2,778; health 2,847; inventory 4,505; coin toss 3,453; rock, paper, scissors 3,674; shop 2,480; escrow 1,754; auction 2,880; multisig 5,343; granary 4,135; coordination 9,162; treasury 3,107. All are under the 24,576 limit.
- Report only. Do not fail CI on a change in gas; compiler work changes it often and legitimately.

### 9. Measure agent repair
- Choose one task for each of the 13 contracts. For ten, use a guard from the ledger that the verifier rejects, preferring one about behaviour, such as who approves or how much is spent, over a deadline bound. For levels 01, 03 and 04, which have no guards, define a one-place text replacement in the script: a wrong view type, a missing clamp and a missing `match` case.
- Do not commit the broken programs under `examples/verum`: they would join the golden and grammar corpora.
- Strip all comments from the program, since they can name the mistake.
- Give the agent the program, the compiler's JSON, the contract's requirements, the Verum guide, reference and agent guide, and a command that compiles. Do not give it the correct program or say what was changed.
- Run it in a fresh directory outside the repository, with a cleaned environment and file access limited to that directory. Check how the installed agent CLI enforces this; if it cannot, use a container or a separate user. If neither works, stop and report it: I6 is not optional.
- Limit each run to 5 compiles and a fixed time.
- Score automatically by I5. For "no weaker", compare the normalised `assert`, `invariant`, `unknowable`, `within`, `check`, `enforce` and refinement clauses with the broken program. Any that is missing or changed goes to a person, who records a decision and a reason.
- Test the scorer on hand-made cheats before spending on agents: a deleted `assert`, an `invariant` replaced by `true`, `check(false)` in front of the payment, an added `.rsh` import, and a changed interface.
- Run 13 tasks 3 times, 39 sessions, on one named model. Ask the repository owner before starting, because of the cost.
- Report first-attempt and final success, number of compiles, and weakened guarantees, by category, with counts and not only percentages. State that 39 runs of small contracts do not predict results on larger ones.

### 10. Complete the scorecard and the documents
- Fill every cell. No cell may be blank; `not evaluated` needs a reason.
- Update the goals table in `research/verum/README.md`, the authorisation, liveness and behavioural-test rows of `capability-matrix.md`, and question 1 and the reduction list in `compiler-correctness.md`.
- Add the new commands to `AGENTS.md` and `manifest.yml`, and an entry to `docs/src/changelog/index.md`.
- Open an issue for each finding marked `compiler issue`, with its minimal program.

### 11. Run the validation commands
- Run every command under `Validation Commands`.

## Testing Strategy
### Unit Tests
- Guard finder: nested parentheses, a guard over several lines, the word `check` in a comment or string, and two identical guards in one file.
- Ledger comparison: missing, extra and wrong entries.
- Repair scorer: the five cheats in step 9, and one honest repair.

### Integration Tests
- The playground check, with the new Foundry files, on all 13 contracts.
- Guard removal on all 36 guards.
- Differential tests on the 13 contracts, and on the mutants.
- One complete repair task with a scripted stand-in for the agent, so that the pipeline is tested without a model.

### Negative Cases
| Contract | What to try | Expected |
|---|---|---|
| I1 | `git diff --name-only` against the base branch | nothing under `hs/` or `js/`, no treasury `.verum` |
| I2 | point the guard script at a missing `solc`; run it with a test filter that matches nothing | both fail; no guard is reported as caught |
| I3 | change a payout in one reference contract | the differential test fails |
| I4 | search the scorecard for a `pass` that links to a `test_known_limit_*` | none |
| I5 | each of the five cheats | scored as failed or sent to review, although some verify |
| I6 | a stand-in agent tries to read `.env`, `index.verum` in the repository, and its own environment | every read is refused, and no named secret is present |
| I7 | kill a run half-way | it is recorded as `incomplete` and counted |
| R1 | add a guard without an entry; delete one that has an entry; change a category | nonzero exit each time |
| R2 | `none` without an explanation | nonzero exit |
| R3 | delete one function from the authority table | nonzero exit |
| R4 | start inside the repository; start with a dummy `AA_DEPLOYER_KEY` exported | refused; or the variable is removed before the agent starts |
| R5 | omit `--runs` | refused before any session starts |

### Edge Cases
- Amounts of 0, 1, the exact balance, one more, and `UInt.max`.
- Deadlines in the past, at the current block, and at `UInt.max`.
- One account in two roles: the buyer is also the seller, or the proposer is also a worker.
- The deployer is a contract that cannot receive ether.
- Stray ether sent before the first step, between steps, and after the end.
- An auction with no bids, and a shop with no stock.

## Acceptance Criteria
1. **AC1** Each of the 13 contracts has numbered requirements, and each requirement is linked to a test, a proof or a finding. Not met if one has no link.
2. **AC2** `scripts/check-verum-guards.py` passes in CI, every guard has a ledger entry, and the repeated-owner and repeated-worker guards are caught by tests. Not met if removing either still passes.
3. **AC3** Every contract that takes money is tested with plain, misdirected and forced ether, and the guarantees page states both balance findings. Not met if deleting the page's text leaves no other statement for Verum users.
4. **AC4** For all 13 contracts, at least 1,000 fuzzed sequences of 16 actions show no unexplained difference between the generated and reference contracts, every function is accepted at least once, and the test fails on all ten accepted mutants that change on-chain behaviour.
5. **AC5** Every state-changing function in every ABI is in the authority table, with a refused caller tested or a statement that it is open to all.
6. **AC6** For every state that holds money there is a test in which it leaves, or a `test_known_limit_*` and a README entry. Each deadline is tested at three blocks.
7. **AC7** The evaluation README has size and gas for the 13 generated contracts and their references, and the command that reproduces them.
8. **AC8** 39 repair runs are recorded with programs and diagnostics, scored by I5, and reported with counts. The scorer rejects or flags all five cheats. Not met if a run is missing from the total.
9. **AC9** The scorecard has 52 cells and none is blank, every finding has a disposition, and I1 holds.

## Validation Commands
Execute every command to validate the feature works correctly with zero regressions.

`reachc` must be on `PATH` or built in `hs/`.

```bash
# The playground, with the new Foundry tests
scripts/check-verum-playground.sh

# More fuzzing than CI uses (AC4)
FOUNDRY_FUZZ_RUNS=1000 scripts/check-verum-playground.sh

# Every guard has a known catcher; every ABI function is in the authority table
python3 scripts/check-verum-guards.py

# The repair pipeline and scorer, without a model
python3 scripts/verum-agent-repair.py --self-test

# Unchanged behaviour elsewhere
scripts/check-verified-examples.sh
scripts/check-verum-testnet.sh
scripts/check-verum-grammar.sh
scripts/check-verum-editor-parser.sh
cd hs && TASTY_PATTERN='/verum/ || /Verum/' TASTY_NO_CREATE=true stack test --fast reach:test:reach-test && cd ..
make sh-lint

# I1: prints nothing
git diff --name-only main...HEAD -- hs js examples/verum/merchant-treasury

# The docs build (Docker), as in CI
. ./DEPS && DOCKER_BUILDKIT=1 docker build --target gen --build-arg DOCS_IMAGE="$DOCS_IMAGE" -f docs/Dockerfile .
```

The full `make hs-test` is not needed while I1 holds, because the compiler does not change.

## Work Breakdown
**Complexity**: L. 11 steps, 11 new files, and two rows of the risk map (`examples/` and `docs/`, both Low) plus unrated scripts; no migration, and one external integration (an agent CLI). Including the P2 areas would make it XL, so they are split off.
**Recommended tickets**: 8
**Project**: Verum playground evaluation

| # | Title | Type | Scope | Domain | Priority | Depends On | AC |
|---|---|---|---|---|---|---|---|
| 1 | Write requirements and a scorecard for the 13 Verum contracts | chore | Step 1: requirements, layer 1 findings, README corrections | docs | 1 | — | AC1 |
| 2 | Check that every guard in the playground is caught when removed | feature | Step 2: script, ledger, two missing tests, CI | python | 1 | — | AC2 |
| 3 | Test modelled against actual balance and document the difference | feature | Step 3: `Balance.t.sol`, guarantees page | solidity | 1 | — | AC3 |
| 4 | Compare generated contracts with hand-written references | feature | Steps 4 and 5: `Reference.sol`, `Differential.t.sol` | solidity | 1 | 1, 2 | AC4 |
| 5 | Test who may call every function in the playground | feature | Step 6: `Authority.t.sol`, ABI coverage check | solidity | 1 | 1, 2 | AC5 |
| 6 | Test deadlines and withdrawal when a party is absent | feature | Step 7: `Liveness.t.sol`, documented limits | solidity | 2 | 1 | AC6 |
| 7 | Publish size and gas for generated and reference contracts | feature | Step 8: `Benchmark.t.sol`, table | solidity | 2 | 4 | AC7 |
| 8 | Measure agent repair and complete the scorecard | feature | Steps 9 to 11: scorer, 39 runs, evidence, final documents | agentic | 2 | 3, 4, 5, 6, 7 | AC8, AC9 |

Tickets 1, 2 and 3 can start at the same time.

## Notes
**What this evidence can and cannot show.**
Differential testing finds differences; it does not prove their absence.
The reference contracts are written by hand, so a misunderstanding shared by both sides goes unnoticed.
That is why the requirements come first (I3).
A mechanical comparison with the source, using the simulator or a new interpreter, is the natural next step.

**Decisions for the repository owner.**
- Approve the cost of the 39 agent sessions, and choose the model, before step 9.
- Decide whether a contract with a liveness limit should be fixed or documented. This plan documents by default, because the examples are for teaching and fixes change goldens. The treasury files must not change.

**P2 areas: separate specs, after this one.**
- *ERC-8001.* Start from `examples/erc8001-atomic-swap`. It records that `acceptCoordination` requires the participant to be the direct caller, so a Reach program cannot make that call for them through `remote()`. Level 12 follows the shape of the standard only. The authority table from step 6 is a useful input.
- *ERC-8107.* Nothing in the repository refers to it, and its text was not consulted for this plan. The first task is to read the current proposal and write down what a Verum contract would need to call.
- *TLA+.* Level 12 is the best first model: several agents, cancellation and a deadline. The liveness table from step 7 gives the properties. It adds a tool (TLC, which needs Java), and models the protocol, not the generated code.

**Dependencies.** No new library. Foundry, Python 3 and the pinned `z3` and `solc` are already required.

**Concurrent work.** While this was planned, uncommitted changes from elsewhere appeared under `hs/src/Reach/Verum`, `hs/grammar`, `vsce/`, `docs/` and `scripts/check-verum-grammar.py`, on `fix/verum-keyword-fields`. Branch from `main` once that work has landed, and repeat the baseline and the guard probe, since a change to the compiler can move the numbers above.
