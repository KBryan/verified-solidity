# Differential testing

`scripts/check-verum-differential.sh` makes the same calls on the [reference interpreter](reference-interpreter.md) and on the emitted contract, and compares what happens.

```text
program.verum ──> verum-interp ─────────────────────> what each call must do ─┐
      │                                                      │ calls          ├─> compare
      └────────> reachc --sol ──> Solidity ──> local EVM <───┘ ──> what it did┘
```

`Replay.sol` makes the calls in Foundry and writes down what happened, without knowing what was expected.
The comparison is in `scripts/verum-differential.py`.

## What is compared

For every call: whether it is accepted; the answer; the ether and tokens of each account, and what the contract holds; events, with their values; every view and every entry of a map that can be read; and whether the program has ended.
After a refused call, all of it must be unchanged, and so must the whole state that the contract stores.

Not compared: gas, the text of an error, the reason for a refusal, and, after an accepted call, internal state that no view shows.
For two programs, [`verum-correspondence.py`](../formal/production-correspondence.md#many-seeds-and-whole-histories) compares that state too, and makes calls whose recipient refuses the money.
The contract could refuse for another reason than the interpreter, and this would not notice.

## Results

| Status | Meaning | Exit code |
|---|---|---|
| `agrees` | every call did the same | 0 |
| `disagreement` | a call did something else | 1 |
| `false-claim` | the interpreter found that a proved claim is false | 1 |
| `rejected-by-verifier` | the program was refused, so there is nothing to run | 3 |
| `unsupported` | the interpreter does not support something in it | 3 |
| `not-covered` | no sequence had a call of some function accepted | 3 |
| `infrastructure` | a tool is missing or failed, or a result is missing | 3 |

Only `agrees` counts as agreement.
A refused call is not one of these: it is an expected result, and the report counts them by reason.

## Sequences

The generator is deterministic: a seed gives the same calls on every machine.
It prefers values near those in the program and near 0 and `UInt.max`, blocks just before and at a deadline, steps that are open, and callers who may call.
It also makes wrong calls: other accounts, other payments, steps that are not open.

```bash
scripts/check-verum-differential.sh out                                  # seed 1, 100 sequences of 16 calls each
SEED=7 SEQUENCES=400 PROGRAMS=09-auction scripts/check-verum-differential.sh out
scripts/check-verum-differential.sh --replay out/cases/NAME.json         # one case, call by call
scripts/check-verum-differential.sh --self-test                          # does this check notice what it should?
```

`out/report.json` has the versions, the digests of each source and contract, and the counts.
For a disagreement, calls are removed from the sequence while it still shows the same difference, and the rest is saved as a case.

## Coverage on 2026-12-25

All 16 programs agree: the 13 levels that there were, the merchant treasury, and the two programs written for tests.
On 2026-12-26, with level 14 and an invariant about a count in level 11, all 17 agree with seed 1.

| Run | Sequences | Calls after deployment | Accepted | Refused | Transfers |
|---|---|---|---|---|---|
| [Seed 1](../evidence/differential/runs/2026-12-25-seed-1.json), with the 15 recorded cases | 1,600 | 18,192 | 12,251 | 5,941 | 3,542 |
| [Seed 4242](../evidence/differential/runs/2026-12-25-seed-4242.json), 400 for each program | see the report | | | | |

With seed 1, calls were refused by the rule on who may call (1,797), the state (1,616), the payment (1,175), a `check` (975), the time (343) and a commitment (35).

## Can it find anything?

A check that always passes proves little.
So mistakes were planted, one at a time, in a scratch copy of the compiler, or in the Solidity that it wrote.
None is in this repository.
Each ran with 60 sequences.

| Planted mistake | Refused by the verifier | Found by the comparison in | Neither |
|---|---|---|---|
| none | - | - | all 16 agree |
| `delete` does nothing | - | `operations` | |
| `checking` of an `api` function is dropped | 8 programs | `09-auction` | |
| `checking` of a step is dropped | 6 programs | `10-multisig-treasury`, `operations` | |
| the block after a `reduce`'s time limit is dropped | - | `09-auction`, `12-agent-coordination` | |
| events are dropped | - | `07-merchant-shop`, `13-token-vault` | |
| Solidity: a step is still possible in the block of its deadline | - | 5 of the 5 it changes | |
| Solidity: the time limit is over one block late | - | 5 of 5 | |
| Solidity: anyone can take a participant's step | - | 6 of 6 | |
| Solidity: a token payment is not taken | - | 1 of 1 | |
| Solidity: the contract does not end | - | 7 of 7 | |
| Solidity: `closeTo` pays whoever calls it | - | 2 of 3 | `08-escrow` |

In `08-escrow` the buyer is both the one who is paid and the only one who can close, so that mistake changes nothing there.
One more, a lowering in which `closeTo` pays its caller, made programs that do not compile.
It says nothing about this check.

The first measurement missed "still possible in the block of its deadline" in three of five programs.
The generator now aims at both sides of each deadline.

These are mistakes that I thought of.
They do not say how many others would be found.

## Disagreements

One was found, and it was the harness that was wrong.

| | |
|---|---|
| Program | `09-auction`, in 14 of the first 100 sequences |
| Shortest case | deploy, and two bids that together exceed 2^256 - 1 wei ([case](../evidence/differential/outside-assumptions/09-auction-more-ether-than-exists.json)) |
| Difference | the interpreter refused the second bid; the contract took it |
| Intended | the guarantees page, "The size of payments": the verifier assumes this cannot happen, which is true of ether |
| Classification | outside the assumptions, so neither the compiler nor the contract is wrong |
| Correction | the interpreter reports such calls as `Broken`, and the generator never pays more ether than there is |
| Test | "cannot be sent more money than there is" in `Test_VerumInterp.hs` |

It shows something else that is worth knowing.
The contract contains a check for this sum, but it adds without looking for overflow, so the check is always true.
The assumption is therefore not enforced when the contract runs.
It matters only for a token that lets somebody pay more than exists; `verify.json` lists it for tokens.

## Recorded cases

[`evidence/differential/cases`](../evidence/differential/README.md) has 15 short sequences, each of which showed a planted mistake.
Every run repeats them, and also fails if the interpreter's answer to one changes.

## In CI

For each pull request, the `examples` job runs the self-test, seed 1 and the recorded cases.
Once a week, and when started by hand, it makes four times as many calls with another seed.
The report is kept as `verum-differential`.
