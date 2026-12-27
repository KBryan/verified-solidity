# Protocol, committed before any of these hunts was run

Written on 2026-12-27 for [`scripts/verum-hunt.py`](../../../../scripts/verum-hunt.py), before an adapter for any pair but 10 existed.

## What was known already

This is not a blind test.
The author, an AI agent (Claude), had read all the contracts, their mistakes and the models before writing this, and also wrote the tool.
Pair 10 was the tool's first fixture, so its result was known.
The result can show that the tool notices mistakes that are known to be there.
It cannot show that it finds mistakes that nobody knows of.

## What is compared

The thirteen pairs of [`solidity-tools/contracts`](../solidity-tools/contracts), against the programs in [`examples/verum`](../../../../examples/verum), all unchanged.
Those programs were not written as models of these contracts, so some differ on purpose.

- `Bad.sol` and `Good.sol` of a pair get the same adapter and the same `functions` and `accepted`.
- Every hunt uses the tool's defaults: seed 1, 500 sequences of 16 calls.
- An adapter is written from what the functions are for.
  It may not mention the mistake, or make a call more likely because of it.
- An adapter tries every function that both have, from every kind of account, with amounts around the limits, before and after each deadline.

## Outcomes

For `Bad.sol`:

| Outcome | Meaning |
|---|---|
| found | the status is `difference`, and one of the differences is the function and kind that the table below gives |
| differs otherwise | the status is `difference`, but none of them is that one; this counts as a miss |
| missed | `no-difference-found`, and the mistake does something in Solidity 0.8 |
| nothing to find | `no-difference-found`, and the mistake does nothing that the model does not do |
| not comparable | the mistake is in something that the model does not have |

For `Good.sol`:

| Outcome | Meaning |
|---|---|
| agrees | `no-difference-found` |
| false alarm | any difference that is not accepted |

An entry in `accepted` is not a false alarm, but it is a cost: somebody had to look at a difference, and decide.
Each one is counted, with its reason, and with how often it happened.
A function that is `ignored`, or a call that is skipped, is counted too.
An entry for a difference that is the mistake itself is not allowed.

## Expected

| Pair | `Bad.sol` | Function and kind |
|---|---|---|
| 01-hello | does not compile | |
| 02-calculator | found | `average`: `only-model-accepts` |
| 03-health | found | `drink`: `different-answer` |
| 04-inventory | found | `points`: `different-answer` |
| 05-coin-toss | not comparable | |
| 06-rock-paper-scissors | found | `open`: `paid-differently` |
| 07-merchant-shop | nothing to find | |
| 08-escrow | found | `expire`: `paid-differently` |
| 09-auction | found | `bid`: `paid-differently` |
| 10-multisig-treasury | found | `approve`: `only-target-accepts` |
| 11-village-granary | not comparable | |
| 12-agent-coordination | found | `execute`: `only-target-accepts` |
| merchant-treasury | nothing to find | |

Every `Good.sol` that compiles is expected to agree.

This differs from the plan ([issue #191](https://github.com/KBryan/verified-solidity/issues/191)) in two places, both decided before running:

- **02** was not expected to differ, because Solidity reverts.
  But the model answers where `Bad.sol` reverts, and that is a difference.
  No money is at risk, so it does not count towards the seven.
- **05 and 11** were expected to agree.
  `Bad.sol` of 05 settles the game in `play`, and has no `open`, so the model is about another game.
  The mistake of 11 is in `ration`, which shares out a fixed 1000, and the model has no such function.
  "Agrees" would say more than was compared.

The seven that matter are 03, 04, 06, 08, 09, 10 and 12, where the mistake does something wrong.

## Differences expected to be harmless

To be accepted, if they show, with the circumstance named:

- 03: the contract refuses a potion over 50, and the model takes any.
- 04: in the model a potion is used up, and in the contract `points` changes nothing.
- 05, 06, 08, 09, 12: after a deadline, the contract lets anybody close, and the model only a participant.
- 07: the contract takes one price for any quantity, and the model the price of each.
- 10: the model accepts an approval when nothing is proposed, and does nothing.
- 11: the contract lets an account join again, and the model does not.

Any other is recorded as not foreseen.

## Changes after the first run

The results of the first complete run are recorded, whatever they are.
An adapter may be corrected afterwards if it is wrong about what a function takes or returns, or does not reach a function at all.
Each correction is listed in the README with what it changed, and both results are given.
The table above does not change.
No pair is taken out because of its result.

# Second benchmark: contracts that others chose

Written on 2026-12-27, before any adapter for these contracts existed and before any of these hunts was run.

## What was known already

The author is the same AI agent, which had just read the 19 contracts with their labels, and the ports.
So this is not a blind test either: only the contracts and their mistakes were chosen by others.
The ports were written earlier, for [another question](../smartbugs/PROTOCOL.md), and not for this tool.

## Population

The 19 contracts that [the sample of SmartBugs Curated](../smartbugs/PROTOCOL.md) already has, at commit `230e649123477eff332742a59a1c7cc6dc286cab`.
None is added or taken out.
The contracts are fetched at that commit and not copied here, because they keep their authors' licences.

## How each is run

- The target is the original source, compiled with the version of solc in `vulnerabilities.json`, or 0.4.11 if that is older.
  So arithmetic wraps, as it did for the people who used it.
- The model is the port: `corrected.verum` if there is one, or else `port.verum` or `mistake.verum`, unchanged.
- Every hunt uses the tool's defaults: seed 1, 500 sequences of 16 calls.
- The adapter follows the rules of the first benchmark, and these:
  - Calls are well formed.
  - One of the actors is a `reenterer`. When a call may pay it, it sometimes makes another call from inside, and the circumstance is then named "from inside".
  - A contract outside the sample that the target calls works in even blocks and fails in odd ones.
- For each contract where a difference is expected, there is also a corrected version: the original with the few lines changed that the script lists.
  The author made these. Whatever differs there and is not accepted is a false alarm.

## Outcomes

As before, with two changes.
**Found** needs the function, the kind and the circumstance of the table.
**No model** is for a contract without a port that verifies.

A contract that is not comparable or has no model counts as **not found**: the headline is out of 19.

## Expected

| Contract | Expected | Shown by |
|---|---|---|
| access_control-constructor_name | found | `missing`: `only-target-accepts` |
| access_control-multiowned | found | `newOwner`: `only-target-accepts` |
| arithmetic-mapping | found | `init`: `only-target-accepts` |
| arithmetic-multitx | found | `run`: `only-target-accepts` |
| bad_randomness-guess | not comparable: the answer can be computed, and no call shows that | |
| bad_randomness-old_blockhash | no model | |
| denial_of_service-auction | missed: the model has the mistake too | |
| denial_of_service-dos_number | not comparable: the model has no loop | |
| front_running-erc20 | missed: the model has the mistake too | |
| front_running-reward | missed: the model has the mistake too | |
| other-crypto_roulette | not comparable: the two draw other numbers | |
| other-open_address_lottery | not comparable: the two draw other numbers | |
| reentrancy-private_eth_cell | found | `Collect`: `only-target-accepts`, from inside |
| reentrancy-token_bank | differs otherwise: it pays more than the holder has, with no reentering | |
| short_addresses-token | missed: calls are well formed | |
| time_manipulation-crowdsale | missed: the model has the mistake too | |
| time_manipulation-lottopollo | differs otherwise: it compares the time with itself, and never pays | |
| unchecked_low_level_calls-block_reward | found | `makeOldFucks`: `only-target-accepts` |
| unchecked_low_level_calls-homey_jar | not comparable: the model has no `Command` | |

So 6 of 19 are expected to be found.
The label of the token bank would be shown by `WithdrawToHolder`: `only-target-accepts`, from inside, which needs an owner who is also a holder.

## When it is little

The spec says that the guide may not recommend the tool if this finds little.
Eight models forbid what the label is about: the two of access control, arithmetic and reentrancy, `block_reward` and the short address.
**Fewer than 6 of those 8 found is little.**

## Differences expected to be harmless

- `private_eth_cell`, `token_bank`: some calls that the model refuses are accepted, and do nothing.
- `erc20`: the contract refuses the address zero, and the model does not.

In `token_bank`, a deposit of 1 ether or less is kept, and its sender gets nothing for it.
That is a loss, so it is not to be accepted.

## Changes after the first run

The same rule as for the first benchmark.

# Third benchmark: is reentrancy told from a call that does nothing?

Written on 2026-12-27, after the second benchmark and before the tool was changed.
In the second, two contracts gave the same alarm with their mistake and without it.

## The change

Now a call from inside that the target accepts and the model refuses is a difference at once.
After the change, what was paid, what is held and what the views say are compared first, with a model that got the outer call only.
If nothing differs, the call from inside did nothing that can be seen, and it is no difference.
The report counts such calls, because a change that no view shows is not seen.

## Contracts

The six reentrancy contracts of SmartBugs Curated that come next in the order of [the sample](../smartbugs/PROTOCOL.md): at most 150 non-blank lines, by the SHA-256 of their path, the 3rd to the 8th.

- `0xbaf51e761510c1a11bf48dd87c0307ac8a8c8a4f`
- `0x7a8721a9d64c74da899424c1b52acbf58ddc9782`
- `0xcead721ef5b11f1a7b530171aab69b16c5e66b6e`
- `modifier_reentrancy`
- `0xaae1f51cf3339f18b6d3f3bdc75a5facd744b0b8`
- `0xb5e1b1ee15c6fa0e48fce100125569d430f1bd12`

When this was committed, the author had seen their names and lengths in this dataset and had not opened them.
It knows `modifier_reentrancy` from the public SWC registry: it is about a call without ether, and the tool calls again only when ether is paid.
None is replaced, whatever it turns out to be.
They are read only after the change to the tool is made and tested on the tool's own fixtures.
The tool is not changed after the first run.

## Rules

Those of the second benchmark, and:

- The models are new, written for this. Each states what users are promised, and must verify.
- **Found** needs a difference `reentering-differs` in a call that pays, and that the corrected version does **not** have a `reentering-differs` for that function.
- The corrected version moves the update before the payment, and changes nothing else that the original does, so that it still does nothing instead of refusing.
- A false alarm is any difference of the corrected version that is not accepted.

## Expected

Five of six found, without false alarms; `modifier_reentrancy` not.
**Fewer than 5, or more than one false alarm, means that the problem is not solved.**

## The second benchmark again

It is run again with the changed tool, and nothing else changed.
Two counts are given: by its table as it was written, and with the kind of the two reentrancy contracts corrected to `reentering-differs` and the stricter rule for "found" above.
Its rule for "little" stays: fewer than 6 of 8.
The second count is made after the results were known, and cannot by itself show that the tool is good.

## Added after reading the six contracts, and before any was run

- Four are banks, one of them (`0xcead…`) with a time until which a balance is locked. Three of the four keep a deposit under a published minimum and credit nothing.
  The model takes that as a gift, as it does a payment without a function. A stricter model would report it in both versions.
- `modifier_reentrancy` pays nothing, as expected.
- In the corrected version of the last, the check for no balance comes after the call to the other contract.
