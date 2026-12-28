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
