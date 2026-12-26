# Evaluation of the playground

Recorded on 2026-12-22, with `reachc` built from `767b097`, Z3 4.12.5, solc 0.8.26 and forge 1.10.1 on macOS (arm64).
It covers the first twelve levels and the merchant treasury in [`examples/verum`](../../../examples/verum/README.md).
[Level 13](#level-13) was added on 2026-12-25 and [level 14](#level-14) on 2026-12-26. They are described separately; the figures elsewhere do not include them.
On 2026-12-26 level 11 got an invariant in place of a guard, so the figures for it are those of the program before that.

Four questions, each answered separately for each contract:

1. **Language**: does the source express the [requirements](requirements.md)?
2. **Verification**: does the compiler reject mistakes, for the right reason?
3. **Runtime**: does the generated Solidity do what the source says?
4. **Agents**: can an AI agent repair a rejected program without weakening its guarantees?

## Scorecard

`pass` means that the checks named under the table found nothing wrong.
It does not mean that nothing is wrong.

| Contract | 1. Language | 2. Verification | 3. Runtime | 4. Agents |
|---|---|---|---|---|
| 01-hello | [pass](requirements.md#01-hello) | [pass](#layer-2) | [pass](#layer-3) | [pass](#layer-4) |
| 02-calculator | [pass](requirements.md#02-calculator) | [pass](#layer-2) | [pass](#layer-3) | [pass](#layer-4) |
| 03-health | [pass](requirements.md#03-health) | [pass](#layer-2) | [pass](#layer-3) | [pass](#layer-4) |
| 04-inventory | [pass](requirements.md#04-inventory) | [pass](#layer-2) | [pass](#layer-3) | [finding F11](#findings) |
| 05-coin-toss | [finding F6](#findings) | [pass](#layer-2) | [pass](#layer-3) | [pass](#layer-4) |
| 06-rock-paper-scissors | [finding F4, F6](#findings) | [pass](#layer-2) | [pass](#layer-3) | [finding F11](#findings) |
| 07-merchant-shop | [pass](requirements.md#07-merchant-shop) | [pass](#layer-2) | [pass](#layer-3) | [pass](#layer-4) |
| 08-escrow | [finding F5](#findings) | [pass](#layer-2) | [pass](#layer-3) | [pass](#layer-4) |
| 09-auction | [finding F4, F5](#findings) | [pass](#layer-2) | [pass](#layer-3) | [pass](#layer-4) |
| 10-multisig-treasury | [pass](requirements.md#10-multisig-treasury) | [finding F10](#findings) | [pass](#layer-3) | [pass](#layer-4) |
| 11-village-granary | [finding F1](#findings) | [finding F10](#findings) | [pass](#layer-3) | [finding F11](#findings) |
| 12-agent-coordination | [finding F4, F5](#findings) | [finding F10](#findings) | [pass](#layer-3) | [pass](#layer-4) |
| merchant-treasury | [finding F4](#findings) | [pass](#layer-2) | [pass](#layer-3) | [pass](#layer-4) |

Findings F7 and F9 are about how ether is counted, and hold for every generated contract.
They are not in the table, because the generated contracts do what the verifier's model says about the ether it knows of.

### Layer 1

The requirements were written from the README and the header comments, before the reference contracts and before the emitted Solidity was read.
Each is linked to a proof, a test or a finding.
Who may call each function, in each state, is in `Authority.t.sol`; whether money can leave is in `Liveness.t.sol`.

### Layer 2

- The rejected variant of each contract is refused with the category it names (`scripts/check-verum-playground.sh`).
- Each of the 40 `check` and `enforce` conditions was replaced by `true`, one at a time (`scripts/check-verum-guards.py`).

| What notices | Guards |
|---|---|
| The verifier | 20 |
| Only a test | 15 |
| Nothing | 5 |

All 20 obligations were read, and each is the fact that the missing guard supplied.
The five that nothing notices cannot be observed on chain, for the reasons in [`guards.json`](../../../examples/verum/foundry-test/guards.json).
Before this evaluation there were ten.
The other five were gaps in the tests, now closed: repeated owners (level 10), one worker named twice (level 12), a stake above the limit (levels 05 and 06), and opening a hand that does not exist (level 06).

### Layer 3

- **Against a second implementation.** `Reference.sol` has an ordinary Solidity contract for each program, written by hand from the requirements.
  `Differential.t.sol` runs random calls on both, and compares whether each is accepted, what it returns, who is paid, and what is held.
  1,000 sequences of 16 calls for each contract, and of 64 for the treasury, found no difference, after one correction (F2).
  Every function is accepted at least once, and the comparison fails for all 15 guards in the "only a test" row.
- **Against the actual balance.** `Balance.t.sol` tries to send ether to each contract outside the program, between all steps.
  Plain sends and wrong function names are refused.
  When ether is forced in, nobody is paid differently, and the actual balance is always the recorded one plus the forced ether.

This is evidence, and not a proof that compilation preserves meaning.
A misreading shared by the program and the reference would go unnoticed.

### Layer 4

[39 repair sessions](../evidence/agent-repair/README.md) with `claude-sonnet-5-6`, three for each contract: 32 passed, and no answer weakened a guarantee.
`pass` means three of three.
The tasks are easy, so this says little about harder repairs.

## Findings

| | Contract | Finding | Evidence | Disposition |
|---|---|---|---|---|
| F1 | 11 | Members did not take equal shares. Each was what was there, divided by everyone who ever joined, so two members received 50 and 25 of 100, and 25 stayed. Now it is divided among those who have not taken theirs. Someone who joins or donates in between still changes the later shares | `GranaryLiveness.test_shares_are_equal_and_nothing_is_left`, `test_known_limit_joining_or_donating_in_between_changes_the_shares` | fix example (done), document limit |
| F2 | 05, 06, 08 | The Verum reference said that in `closeTo(P, f)`, `P` publishes. Any participant of the program can, and `P` is paid. Accounts that are not participants cannot | found by the comparison, as a mistake in the reference contracts; `Authority.t.sol` | fix docs (done) |
| F3 | 04 | A potion with 0 doses could be used once, for 10 points | `InventoryTest.test_a_potion_with_no_doses_does_nothing` | fix example (done) |
| F4 | 06, 09, 12, treasury | A recipient that refuses ether stops the step that pays it, and with it everyone else paid in that step. In a draw (06) both stakes are locked; in 12 the other worker loses their share | four `test_known_limit_*` in `Liveness.t.sol`, `AuctionLimitTest` | document limit |
| F5 | 08, 09, 12 | After the deadline only one named account can end the program. In 08 and 12 the money is theirs. In 09 it is the highest bidder's, and an absent seller locks it | three `test_known_limit_*` in `Liveness.t.sol` | warn (done: `RW0007` for 08, 09 and the treasury, not for 12), document limit |
| F6 | 05, 06 | Nothing limits the deadlines, so Alice can choose one that never comes. Bob can see it before he plays. Nor were they compared: if the second was not after the first, Bob could play and take both stakes at once. This is now refused | two `test_known_limit_a_far_deadline_*` in `Liveness.t.sol`; `test_the_deadlines_are_in_order`, `test_alice_can_answer_the_latest_play` | fix example (order, done), document limit |
| F7 | all | Ether sent outside the program was accepted, even after the program had ended, and could never leave. So was ether sent with a misspelled function name. Both are now refused. Ether that is forced in cannot be | `Balance.t.sol`, [`stray-ether`](../../../examples/stray-ether/README.md) | fix compiler (done), document limit |
| F8 | 10 | **`approve()` did not say what it approved.** An owner could propose a small payment, wait for another to approve it, and replace the proposal first. The approval then paid the new one, so one dishonest owner could take everything. The verifier's claim, that two owners agreed, was proved and was not what was meant | `MultisigLiveness.test_a_replaced_proposal_cannot_use_the_approval`, `test_a_repeated_proposal_cannot_use_a_late_approval` | fix example (done) |
| F9 | all | The verifier assumes that a payment never makes the recorded balance exceed `UInt.max`, so `total + amount` needs no guard when an invariant ties `total` to the balance. This is true of ether. For a token it relies on the token. `verify.json` lists the assumption for tokens, and not for ether, where it always holds | [`payment-bound.verum`](../evidence/limits/payment-bound.verum) | fix docs (done), fix compiler (done, [#69](https://github.com/KBryan/verified-solidity/issues/69)) |
| F10 | 10, 11, 12 | The verifier does not notice when the rule for who may act is removed from `propose`, `takeRation`, `accept` or `cancel`, because no `assert` states it | `guards.json`, entries caught by tests only | fix compiler (done) |
| F11 | 04, 06, 11 | An agent that repaired the program also changed what it does, in 7 of 39 sessions. In 04 and 11 it did what the requirement says and the program does not (F3, F1), so the hidden tests and the requirements disagreed | [agent-repair](../evidence/agent-repair/README.md) | fix examples (done); the sessions were not repeated |

For F10, adding `assert(isOwner(this))` to `propose`, `assert(this == first or this == second)` to `accept`, and `assert(this == Proposer)` to `cancel` was tried.
Each program still verified, and was rejected once the `check` was removed.
[Proposal 2](../proposals/README.md#2-say-who-may-call-an-api) now adds both together: with a compiler changed to leave out the `check`, every program with a rule is rejected.
Changing the rule itself, as `guards.json` does, is still caught only by tests in these places.

F1, F3, F8 and the order of the deadlines in F6 were fixed after the evaluation, and the figures in this report include the fixes.
The agent sessions ran before all of these but F8.

For F8, an approval now gives the number, payee and amount of the proposal, and an `assert` makes the verifier prove that they are those of the payment.
The number is needed as well as the terms: without it, a proposer could repeat a payment and use an approval that arrived late.

## Size and gas

Generated contract / hand-written reference, for one successful use of each (`Scenarios.sol`).
Both are compiled by solc 0.8.26 for `paris`, with `via_ir` and the optimizer at its default of 200 runs.
Each call is a transaction of its own, so its gas includes the 21,000 that every transaction costs.

| Contract | Size, bytes | Ratio | Deployment gas | Ratio | Gas of each call, in order | Ratio of the sums |
|---|---|---|---|---|---|---|
| 01-hello | 1,703 / 259 | 6.6 | 559,530 / 141,357 | 4.0 | 44,893 / 43,512 | 1.0 |
| 02-calculator | 2,818 / 289 | 9.8 | 800,231 / 147,879 | 5.4 | 40,037 / 21,773; 40,050 / 21,718 | 1.8 |
| 03-health | 2,889 / 290 | 10.0 | 837,466 / 170,197 | 4.9 | 42,227 / 26,587; 42,000 / 26,602 | 1.6 |
| 04-inventory | 4,608 / 484 | 9.5 | 1,187,275 / 189,651 | 6.3 | 108,727 / 65,964; 56,012 / 28,674; 74,696 / 31,723 | 1.9 |
| 05-coin-toss | 3,469 / 1,746 | 2.0 | 1,055,740 / 465,709 | 2.3 | 108,634 / 50,564; 88,435 / 36,631 | 2.3 |
| 06-rock-paper-scissors | 3,690 / 1,919 | 1.9 | 1,103,450 / 502,715 | 2.2 | 88,674 / 52,719; 83,265 / 36,228 | 1.9 |
| 07-merchant-shop | 2,516 / 681 | 3.7 | 811,345 / 258,953 | 3.1 | 65,835 / 44,190; 78,961 / 44,190 | 1.6 |
| 08-escrow | 1,789 / 825 | 2.2 | 669,091 / 264,618 | 2.5 | 96,755 / 53,149 | 1.8 |
| 09-auction | 2,911 / 704 | 4.1 | 919,026 / 283,630 | 3.2 | 105,524 / 65,243; 78,007 / 54,823; 79,770 / 52,553 | 1.5 |
| 10-multisig-treasury | 5,849 / 1,341 | 4.4 | 1,555,867 / 379,061 | 4.1 | 114,028 / 50,449; 168,507 / 110,330; 120,374 / 48,367 | 1.9 |
| 11-village-granary | 4,190 / 712 | 5.9 | 1,104,186 / 238,870 | 4.6 | 87,198 / 65,907; 70,098 / 48,807; 90,947 / 50,383; 66,166 / 43,611 | 1.5 |
| 12-agent-coordination | 9,236 / 1,631 | 5.7 | 2,409,211 / 440,256 | 5.5 | 94,289 / 43,919; 97,177 / 26,766; 127,643 / 45,309 | 2.8 |
| merchant-treasury | 3,143 / 513 | 6.1 | 897,899 / 195,890 | 4.6 | 90,853 / 50,361; 57,128 / 33,569 | 1.8 |

All are well under the limit of 24,576 bytes.
Over a whole use, calls cost from 1.0 to 2.8 times as much as the reference, and deployment from 2.2 to 6.3 times.

The generated contracts do more.
Each step checks that the contract is at that step and not locked, reads and writes its whole saved state, can refuse a call made for an older state, and logs the call.
Each `api` can be called in two ways.
The references were written to be compared and not to be small, so read the ratios as rough.

## Level 13

The token vault came later, with the same checks except repairs by an agent.

- **Language**: it states its [requirements](requirements.md#13-token-vault).
- **Verification**: 267 theorems. Its three rejected variants are refused for the right reason.
  The verifier notices when two of its three guards are removed; a test notices the third.
  Of nine other mistakes in [`guards.json`](../../../examples/verum/foundry-test/guards.json), it notices seven.
  **It accepts the other two, which pay or credit the wrong account**, and tests catch them.
- **Runtime**: it agrees with a hand-written vault on random calls, in what each account has and owns, answers, events, and what is held.
- **Limits**: tokens that take a fee, and tokens sent directly.

| | Generated | Hand-written | Ratio |
|---|---|---|---|
| Size, bytes | 6,202 | 1,097 | 5.7 |
| Deployment gas | 1,625,076 | 324,047 | 5.0 |
| First deposit into the vault | 190,094 | 108,853 | 1.7 |
| First deposit of another account | 138,794 | 74,653 | 1.9 |
| Another deposit | 102,134 | 57,553 | 1.8 |
| Withdrawal | 101,753 | 52,446 | 1.9 |

While it was written, the verifier was found to [accept false claims](../compiler-correctness.md), among them a vault that anyone can empty.
That was fixed first, and `rejected-withdraw-all.verum` is that vault.

## Level 14

The pull auction is level 09 without findings F4 and F5, with the same checks except repairs by an agent.

- **Language**: it states its [requirements](requirements.md#14-pull-auction).
- **Verification**: 548 theorems. Its two rejected variants are refused for the right reason.
  The verifier notices when one of its five guards is removed, and tests notice the others.
  Of five other mistakes in [`guards.json`](../../../examples/verum/foundry-test/guards.json), it notices the two that change the sum of what is owed.
  **It accepts the other three, which owe or pay the wrong account**, and tests catch them.
- **Runtime**: it agrees with a hand-written auction, and with the [reference interpreter](../assurance/reference-interpreter.md), on random calls.
  The interpreter learned `thisConsensusTime()` and `Map.count` for this level and level 11.
- **Limits**: the contract never ends, so what nobody collects stays there.

| | Generated | Hand-written | Ratio |
|---|---|---|---|
| Size, bytes | 5,702 | 825 | 6.9 |
| Deployment gas | 1,568,673 | 287,524 | 5.5 |
| First bid | 138,002 | 82,108 | 1.7 |
| Higher bid | 143,602 | 67,808 | 2.1 |
| Closing | 113,948 | 67,872 | 1.7 |
| Collecting | 83,481 | 33,367 | 2.5 |

With the same compiler, level 09 takes 108,510 for the first bid and 81,010 for a higher one: recording a debt costs more than paying it at once.

## Reproducing it

```bash
export FOUNDRY_SOLC_VERSION=0.8.26
FOUNDRY_FUZZ_RUNS=1000 scripts/check-verum-playground.sh out
python3 scripts/check-verum-guards.py out
(cd out/foundry && forge test --isolate --match-test test_benchmark -vvvv | grep -E 'emit (Size|Create|Step)')
python3 scripts/verum-agent-repair.py --self-test
```
