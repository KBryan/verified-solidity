# Evidence: Verum on vulnerabilities that others chose

Recorded on 2026-12-23, with `reachc` built from this repository, Z3 4.12.5, solc 0.8.26, forge 1.10.1 and Slither 0.11.6 on macOS (arm64).

The [comparison with Solidity's tools](../solidity-tools/README.md) used mistakes that were chosen because Verum rejects them.
This one uses [SmartBugs Curated](https://github.com/smartbugs/smartbugs-curated): 143 vulnerable Solidity contracts, collected and labelled by others.
[`PROTOCOL.md`](PROTOCOL.md) fixed the sample, the rules and the outcomes before any contract was read.

## Answer

Of a sample of 19 contracts, two from each category but one:

| Outcome in Verum | Contracts |
|---|---|
| The mistake cannot be written | 8 |
| Rejected, with no property from the author | 2 |
| Rejected only if the author states the property | 3 |
| **Accepted** | **5** |
| Verum cannot express the contract | 1 |

- **Verum is strong against reentrancy, ignored failures, unbounded loops, uninitialized variables and arithmetic.** Most of this is the design of the language, not the verifier.
- **Verum does nothing about front-running, block time, or a recipient that refuses payment.** All five accepted mistakes are of these kinds.
- **Missing authorization is accepted unless the author states the rule**, as [finding F10](../../evaluation/README.md#findings) says.
- **This found a bug in Verum**: `unknowable` accepted false claims. It is fixed, which moved one contract from accepted to rejected if stated; see [A gap in `unknowable`](#a-gap-in-unknowable).

Slither reports the labelled mistake in 8 of the same 19 contracts.
The two are complementary: Slither reports the two uses of block time that Verum accepts, and Verum stops the arithmetic, authorization and randomness mistakes that Slither does not report, the last two if the rule is stated.
Neither notices the other three that Verum accepts.

## The sample

| Contract | Outcome in Verum | Slither | Still possible in Solidity 0.8? |
|---|---|---|---|
| [multiowned](ports/access_control-multiowned/mistake.verum): anyone can add an owner | rejected if stated | missed | yes |
| [constructor name](ports/access_control-constructor_name/mistake.verum): anyone can become the owner | rejected if stated (1) | missed | the effect, yes |
| [multitx](ports/arithmetic-multitx/mistake.verum): underflow | rejected | no detector | reverts |
| [mapping](ports/arithmetic-mapping/mistake.verum): underflow | rejected | no detector | reverts |
| [guess the number](ports/bad_randomness-guess/mistake.verum): the answer comes from the block | rejected if stated (5) | missed | yes |
| [old blockhash](ports/bad_randomness-old_blockhash/refused.verum) | not expressible | missed | yes |
| [dos_number](ports/denial_of_service-dos_number/refused.verum): a loop as long as the caller asks | impossible | missed | yes |
| [auction](ports/denial_of_service-auction/mistake.verum): a leader who refuses the refund | **accepted** | missed | yes |
| [ERC20](ports/front_running-erc20/mistake.verum): `approve` can be overtaken | **accepted** | no detector | yes |
| [reward](ports/front_running-reward/mistake.verum): the reward can be lowered before a claim | **accepted** | no detector | yes |
| [roulette](ports/other-crypto_roulette/refused.verum): uninitialized storage | impossible | caught | no |
| [lottery](ports/other-open_address_lottery/refused.verum): uninitialized storage | impossible | caught | no |
| [token bank](ports/reentrancy-token_bank/port.verum): reentrancy | impossible | caught | yes |
| [eth cell](ports/reentrancy-private_eth_cell/port.verum): reentrancy | impossible | caught | yes |
| [short address](ports/short_addresses-token/port.verum) | impossible (2) | no detector | no |
| [lottopollo](ports/time_manipulation-lottopollo/mistake.verum): block time | **accepted** (3) | caught | yes |
| [crowdsale](ports/time_manipulation-crowdsale/mistake.verum): block time | **accepted** (3) | caught | yes |
| [block reward](ports/unchecked_low_level_calls-block_reward/port.verum): a failed call is ignored | impossible | caught | yes |
| [honey jar](ports/unchecked_low_level_calls-homey_jar/refused.verum): a failed call is ignored | impossible (4) | caught | yes |

1. Verum has no constructor to misspell. The port has the effect of the mistake instead, a function that makes its caller the owner, so that Verum gets no credit for the name alone.
2. Because of solc, whose decoder has refused short calls since 0.5, and not because of Verum.
3. Whether this is a mistake is doubtful: the crowdsale compares the block's time with a date, which most reviewers would accept. By the protocol the label is kept.
4. A call with any data to any contract cannot be written, so the port has no counterpart of `Command`.
5. Accepted when first recorded, because of the bug below. There is no corrected twin, because a fair game needs a commitment and so another protocol.

Three of the eight impossible mistakes are impossible in current Solidity too, and the two arithmetic ones revert.
The dataset is written in Solidity 0.4, so it makes any newer language look good.

## A gap in `unknowable`

In the guessing game the answer is the block's time modulo 256.
When this was first recorded, stating that a player cannot know it, `unknowable(Guesser, Host(answer))`, **was accepted as proved**, and [`test_guess_works`](test/Attacks.t.sol) computes the answer and wins.
Looking for the cause found a worse case: publishing `fromSome(_s, 0)`, which is the secret itself, was accepted too.
Both are now rejected.

There were four causes, all inherited from Reach:

| Cause | Where | Example that was accepted |
|---|---|---|
| The results of `fromSome`, `isSome` and similar were not linked to what they were computed from | `Verify/Knowledge.hs` | [`secret_from_some`](secrecy/secret_from_some.verum), [`secret_is_some`](secrecy/secret_is_some.verum) |
| Nothing followed what can be computed from a known value | `Verify/Knowledge.hs` | [`computed_from_published`](secrecy/computed_from_published.verum), [`time_of_the_block`](secrecy/time_of_the_block.verum) |
| A variable that only the claim mentions was removed before the claim was checked | `CollectCounts.hs` | the same |
| The claim was moved before the local step that defines its variable | `Linearize.hs` | `hs/t/n/verum_unknowable_local.verum` |

[`secrecy/`](secrecy) has the probes, and `hs/t/{y,n}/verum_unknowable_*` are regression tests.
One gap is left, which is [documented](../../../../docs/src/guide/verum-guarantees/index.md) as an assumption: [`gap_unsalted_hash`](secrecy/gap_unsalted_hash.verum) is accepted, although Bob can hash all 1000 possible secrets.

The probes were chosen by looking for mistakes, and do not show that the check is now complete.

## Slither on the whole dataset

Labels reported, by category ([`slither.json`](slither.json)):

| Category | Reported |
|---|---|
| reentrancy | 30 of 30 |
| unchecked low-level calls | 71 of 75 |
| other | 3 of 3 |
| time manipulation | 5 of 7 |
| access control | 7 of 19 |
| bad randomness | 8 of 31 |
| denial of service | 1 of 7 |
| arithmetic | 0 of 23 (no detector) |
| front-running | 0 of 7 (no detector) |
| short addresses | 0 of 1 (no detector) |
| **all** | **125 of 203** |

Three contracts, with four labels, are left out because Slither failed on them.
This is far more than the 1 of 13 (which solc refuses) in the other comparison, and shows how much the choice of mistakes decides.
Slither's reports on correct contracts are not counted here.

## Limits

- **19 contracts are few.** The counts say which kinds of mistake Verum stops, not how often. Two of each category is not how often they occur.
- The ports were written by an AI agent (Claude), which also judged them. The comments in each say what was left out. The outcomes follow from what the compiler does, except that a person has to agree that a port has the mistake.
- The corrected twins exist only where a mistake is rejected.
- A label is counted as reported by Slither if a detector for its category names a statement or function that includes the line. This is generous to Slither.
- Where a contract names a compiler older than Slither supports, 0.4.11, 0.4.18 or 0.4.25 was used.
- "Impossible" is about Verum's own code. A `.rsh` module, or a contract that is called with `remote`, can do what it likes.

## Reproducing it

```bash
scripts/check-verum-smartbugs.py          # the ports, secrecy/ and the attacks; CI runs this

git clone https://github.com/smartbugs/smartbugs-curated && git -C smartbugs-curated checkout 230e649123477eff332742a59a1c7cc6dc286cab
uv venv --python 3.12 venv && uv pip install --python venv/bin/python slither-analyzer==0.11.6 solc-select
export VIRTUAL_ENV=$PWD/venv
for v in 0.4.11 0.4.13 0.4.15 0.4.16 0.4.18 0.4.19 0.4.21 0.4.22 0.4.23 0.4.24 0.4.25 0.5.0; do venv/bin/solc-select install $v; done
SLITHER=venv/bin/slither scripts/smartbugs-slither.py smartbugs-curated
```

Each takes about 15 seconds.
The contracts of the dataset are not copied here, because they keep their authors' licences.
Neither script is run in CI.
