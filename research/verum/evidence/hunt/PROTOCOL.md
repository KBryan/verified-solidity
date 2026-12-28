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
