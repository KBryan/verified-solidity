# Evidence: does `verum-hunt` notice mistakes that are known to be there?

Recorded on 2026-12-27, with reachc 0.1.16, solc 0.8.26, and forge 1.10.1 and 1.11.0 on macOS (arm64).
The rules are in [`PROTOCOL.md`](PROTOCOL.md), which was committed before the adapters and before the first run.

## Answer

[`verum-hunt.py`](../../../../examples/verum-hunt/README.md) compared the [thirteen pairs of contracts](../solidity-tools/README.md) with the Verum programs of the same names.

| | |
|---|---|
| Mistakes that do something wrong in Solidity 0.8, and can be compared | 7 of 7 found |
| Corrected contracts with a difference that was not accepted | 0 of 12 |
| Harmless differences that a person had to accept first | 11, in 10 of the 12 pairs |

**This is not evidence that the tool finds bugs that nobody knows of.**
The author knew each mistake, and wrote the tool and the adapters.
It shows that the comparison works on more than the contract that it was built with, and what it costs.

## Results

| Pair | `Bad.sol` | Shown by | Calls in the shortest case | `Good.sol` | Accepted |
|---|---|---|---|---|---|
| 01-hello | does not compile | | | | |
| 02-calculator | found (1) | `average`: only the model accepts | 1 | agrees | 0 |
| 03-health | **found** | `drink`: another answer | 1 | agrees | 1 |
| 04-inventory | **found** | `points`: another answer | 2 | agrees | 1 |
| 05-coin-toss | not comparable (2) | | | agrees | 1 |
| 06-rock-paper-scissors | **found** | `open`: paid differently | 2 | agrees | 1 |
| 07-merchant-shop | nothing to find (3) | | | agrees | 2 |
| 08-escrow | **found** | `expire`: paid differently | 1 | agrees | 1 |
| 09-auction | **found** | `bid`: paid differently | 2 | agrees | 1 |
| 10-multisig-treasury | **found** | `approve`: only the contract accepts | 2 | agrees | 1 |
| 11-village-granary | not comparable (4) | | | agrees | 1 |
| 12-agent-coordination | **found** | `execute`: only the contract accepts | 1 | agrees | 1 |
| merchant-treasury | nothing to find (3) | | | agrees | 0 |

1. Solidity reverts where the model answers. No money is at risk, so it is not one of the seven.
2. `Bad.sol` settles the game at once, and has no `open`. The mistake is a secret that everybody can read, which no comparison of calls can show.
3. Solidity reverts, and so does the model.
4. The mistake is in `ration`, which the model does not have. "Agrees" is about `join` only.

Every outcome is the one that the protocol expected.
No adapter was changed after the first run.
Seeds 2 to 7 give the same outcomes, and both versions of Foundry the same [`results.json`](results.json), which also has how often each function was accepted.

## What accepting a difference costs

The programs were not written as models of these contracts, so ten pairs differ on purpose somewhere.
Each of the 11 entries was foreseen in the protocol, which was possible because both sides had been read.

An accepted difference is also a place where nothing is compared.
In 08, the contract lets anybody close after the deadline, and the model only the buyer.
That is accepted, so what a stranger's call pays is not compared, and in `Bad.sol` it pays nobody.
This happened 472 times, and the mistake was found only because the buyer closes too.
The first wording of the reason said that the contract "pays the same account".
Nobody had checked that, and in `Bad.sol` it is false, so the wording was corrected after the first run.
The results did not change.

**A better model has fewer accepted differences.**
Somebody who writes a model for one contract can write it to agree with what that contract is meant to allow.

## Limits

- The contracts are small, and a wrong call is found within two. Real contracts need longer sequences, and an adapter that reaches them.
- `execute` in 12 was accepted by both only 17 times in 8000 calls. A function that needs three steps in order is already rare for random calls.
- The mistakes were chosen because Verum rejects them, which favours it.
- All contracts start empty, hold no tokens and have no proxy.
- Writing the eleven new adapters took one session of an agent that had just read everything. It says nothing about the time that a person needs.

## Reproducing it

```bash
scripts/check-verum-hunt-pairs.py    # half a minute; fails if the results are not those in results.json
```

It runs in CI.

# Second benchmark: contracts that others chose

Recorded on 2026-12-27, with the same versions, and with the tool as it was then.
The tool was changed afterwards; see the [third benchmark](#third-benchmark-is-reentrancy-told-from-a-call-that-does-nothing), which also has this one again.
The rules are in the [second part of the protocol](PROTOCOL.md#second-benchmark-contracts-that-others-chose), committed before the adapters and before the first run.
The adapters were committed together with the results, so the history shows only that the rules came first.

## Answer

**By the rule that was set before, this is little.**

| | |
|---|---|
| Labelled mistakes found | **5 of 19** |
| Of the 8 that the model forbids | **5; fewer than 6 is little** |
| Corrected contracts with a difference that was not accepted | **3 of 8** |

| Contract | Expected | Got | Corrected |
|---|---|---|---|
| access_control-constructor_name | found | **found** | agrees |
| access_control-multiowned | found | **found** | agrees |
| arithmetic-mapping | found | **found** | agrees |
| arithmetic-multitx | found | **found** | agrees |
| unchecked_low_level_calls-block_reward | found | **found** | agrees |
| reentrancy-private_eth_cell | found | **not found** (1) | false alarm |
| reentrancy-token_bank | differs otherwise | differs otherwise (1) (2) | false alarm |
| time_manipulation-lottopollo | differs otherwise | differs otherwise (3) | false alarm (4) |
| denial_of_service-auction, front_running-erc20, front_running-reward, short_addresses-token, time_manipulation-crowdsale | missed | missed | |
| guess, dos_number, roulette, lottery, homey_jar | not comparable | not run | |
| old_blockhash | no model | not run | |

1. There is a difference when the contract is reentered, but the corrected contract has the same one.
   Both do nothing when somebody asks for too much, instead of refusing, and the tool takes that for a second payment.
   **So the difference does not show the mistake**, and somebody who reads it cannot tell the two contracts apart by it.
   The protocol also gave the wrong kind: the tool calls it `reentering-differs`. With the right name these would have counted as found, and that would have been wrong.
2. It keeps a deposit of 1 ether or less and gives nothing for it, and lets its owner pay out more than a holder has. Neither is what the label is about.
3. `draw` is not payable, so the contract refuses all money and cannot be used. The protocol gave another reason, which was a misreading.
4. In one sequence of 500: the model starts some seconds after the contract, and a call came at exactly 24 hours.

These corrected contracts needed accepted differences or skipped calls, of 8000 calls each; the others needed none:

| Corrected contract | Entries | Calls accepted by an entry | Skipped |
|---|---|---|---|
| reentrancy-private_eth_cell | 1 | 2629 | 0 |
| reentrancy-token_bank | 4 | 4235 | 0 |
| unchecked_low_level_calls-block_reward | 0 | 0 | 6039 |

What the target pays in an accepted call is not compared.
None of these adapters compares a view, although some of the contracts have views of balances; the ports have none to compare them with.

## What this says

- It finds a call that should have been refused, if the model refuses it.
- It finds nothing that the model gets wrong too. The five misses are the kinds that Verum accepts, and a short call, which no adapter here makes.
- **It does not find reentrancy in contracts that do nothing instead of refusing**, which is how many contracts from 2017 and 2018 are written. This can probably be corrected in the tool, by comparing what was paid. It was not, because a correction made for these two contracts needs others to be tested on.

## What changed after the first run

The first run gave 0 found, because the script compared an empty circumstance with none.
Three corrections, and nothing in the tool, the table or the rule:

- The script, for that.
- Four adapters did not send data with an unknown selector, which these contracts accept. Two corrected contracts were `not-covered` until they did.
- The corrected `lottopollo` is payable now.

The five were in the first run too, with the same functions and kinds.
Seeds 2 to 4 find the same five. With them the corrected token bank agrees, because its case is rare: one sequence of 500.
Both versions of Foundry gave the same results; [`results-smartbugs.json`](results-smartbugs.json) now has those of the changed tool.

## Reproducing it

```bash
git clone https://github.com/smartbugs/smartbugs-curated && git -C smartbugs-curated checkout 230e649123477eff332742a59a1c7cc6dc286cab
scripts/check-verum-hunt-smartbugs.py smartbugs-curated solcs    # under a minute; fetches old versions of solc into solcs/
```

It is not run in CI, because it fetches the contracts and the compilers.

# Third benchmark: is reentrancy told from a call that does nothing?

Recorded on 2026-12-27, with the same versions.
The rules are in the [third part of the protocol](PROTOCOL.md#third-benchmark-is-reentrancy-told-from-a-call-that-does-nothing).
They were committed before the tool was changed, and the change before the six contracts were read.

## Answer

**The problem is solved for contracts of this kind.**
Five of six were found, which is what the protocol expected and the least that it asked for, and no corrected contract gave a false alarm.

| Contract | Original | Corrected |
|---|---|---|
| `0xbaf5…` ETH_VAULT | **found** | agrees |
| `0x7a87…` PrivateDeposit | **found** | agrees |
| `0xcead…` WALLET | **found** | agrees |
| `0xaae1…` DEP_BANK | **found** | agrees |
| `0xb5e1…` Private_Bank | **found** | agrees |
| `modifier_reentrancy` | missed: it pays no ether, so no call is made from inside | agrees |

These are the results of the first run, with nothing changed after it.
Seeds 2 to 4 and both versions of Foundry give the same outcomes.
All six needed at least one accepted difference, because they do nothing instead of refusing.
Of 8000 calls on each corrected contract, that was 2629 in DEP_BANK, 2192 in ETH_VAULT, 3991 in `modifier_reentrancy`, 2192 in Private_Bank, 2149 in PrivateDeposit and 2937 in WALLET.
The shortest cases have two or three calls, need no privileged account, and say what was taken: in `Private_Bank`, 1.5 ether where the model pays 0.5.

## The second benchmark again

| | Before | Changed tool, the same table | The kind corrected, and a stricter rule |
|---|---|---|---|
| Found | 5 of 19 | 5 of 19 | 7 of 19 with seed 1; **6 of 19 with seeds 2 to 4** |
| Of the 8 that the model forbids | 5 | 5 | 7 with seed 1; **6 with seeds 2 to 4** |
| False alarms | 3 of 8 | 1 of 8 | 1 of 8 |

The two that the last column adds are the two of reentrancy: the difference is now there in the original, and not in the corrected contract.
The table of the protocol has the wrong name for that difference, so by its letter they still do not count, and **5 of 8 is still little**.
The last column was decided when the results were known.
It is for the reader to weigh, and not a passed test.
The token bank is reentered successfully in only one sequence of 500 with seed 1, and in none with the others.

**The corrected token bank corrects three mistakes, not only the labelled one**: it also refuses a small deposit, and a payment of more than a holder has.
With only the order of the payment corrected, it still has four differences.
They are real mistakes, but by the rule it would count as a false alarm, and there would be 2 of 8.

The false alarm that is left is in `lottopollo`, whose model starts some seconds after the contract.

## Limits

- **The five are nearly the same contract.** They are copies of one kind of trap from 2018. This shows that the change was not fitted to two of them, and not that reentrancy is found in other designs.
- Reentering without a payment is not tried: not in `modifier_reentrancy`, and not with tokens that call their holders.
- In the five corrected banks, a payment that fails still takes the balance, which the originals do not do. No account here refuses a payment.
- The models take a deposit under the published minimum as a gift, as the contracts do. A stricter model would report it.
- The author of the models, the adapters, the corrected versions and the tool is the same AI agent.

# After a review

Recorded on 2026-12-27.
Four other AI agents, which had not written any of this, reviewed the work above. No person has.

**The change that the third benchmark tested could hide a theft.**
A call from inside that the model refuses was counted as doing nothing if nothing that was compared had changed.
In a vault without views of its balances, an account moved its balance to another one while it was being paid, and that one took the money later, in a call that `hunt.json` accepted.
The tool before the change reported it, and the changed one gave `no-difference-found`.

Now such a call must also leave all storage as it was, of every contract.
What it changes and puts back, such as a lock, does not count.
The vault is reported again, and the corrected vault still agrees.

All three benchmarks were run again.
**Every outcome is the same**, with seeds 1 to 4 for the second and the third.
The files have other counts for the originals of DEP_BANK, WALLET and PRIVATE_ETH_CELL, whose sequences now end sooner.
The six contracts of the third were known by then, so for this change they are no new test.

The review also found that a hunt that failed could be scored as found; none had failed.
It added the counts of accepted calls, the seeds and the note on the token bank above.

What is still not seen, in this kind of call: what it answered, its events, and transient storage.
