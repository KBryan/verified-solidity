# Evidence: Solidity's own tools on the mistakes that Verum rejects

Recorded on 2026-12-23, with solc 0.8.26 and its SMTChecker (CHC engine, Z3 4.12.5), Slither 0.11.6 and forge 1.10.1 on macOS (arm64).

## Question

Each of the thirteen programs in [`examples/verum`](../../../../examples/verum/README.md) has a `rejected-*.verum` variant with one plausible mistake.
If the same mistake is made in Solidity, do Solidity's tools notice?

## Answer

| | Mistakes caught, of 13 |
|---|---|
| Verum, all thirteen | 13, by construction: they were chosen because Verum rejects them |
| Verum, counting only those that need no property from the author | 8 |
| solc alone | 1 |
| solc and Slither | 1 |
| solc and SMTChecker, no property written | 5 |
| solc and SMTChecker, with the right property written | 12 |

**With the right property, SMTChecker is nearly as good as Verum on these contracts.**
It had no false alarms on the corrected contracts in that mode.
The difference is what happens when nobody writes the property, or runs the tool:

- Verum caught three mistakes with no property that the Solidity tools caught only with one: a forgotten case (04), and money left behind (06, 08).
- Verum proved secrecy (05), which an `assert` cannot state. It needs `unknowable` in the program.
- Verum emits no Solidity for a rejected program. SMTChecker is off by default, and its findings are warnings.

This does not show that Verum is safer than Solidity in general; see [Limits](#limits).

## Results

| Contract | Mistake | In Solidity 0.8 | Slither | SMTChecker, no property | SMTChecker, with property | Verum |
|---|---|---|---|---|---|---|
| 01-hello | text in a number | does not compile | | | | built in |
| 02-calculator | `(a + b) / 2` | reverts | missed | caught | not needed | built in |
| 03-health | healing past 100 | **wrong result** | missed | hint only (1) | caught | refinement type |
| 04-inventory | a forgotten case | **wrong result** | missed | missed | caught, as a warning (2) | built in |
| 05-coin-toss | the secret is published | **Bob always wins** | missed (3) | missed | cannot be stated | `unknowable` |
| 06-rock-paper-scissors | a draw forgets Bob | **money stuck** | missed | missed | caught | built in |
| 07-merchant-shop | selling more than the stock | reverts | missed | caught | caught | built in |
| 08-escrow | nothing is paid at the deadline | **money stuck** | missed | missed | caught | built in |
| 09-auction | the losing bid is kept | **money stuck** | missed | missed | caught | invariant |
| 10-multisig-treasury | approving one's own payment | **theft** | missed | missed | caught | `assert` |
| 11-village-granary | sharing among nobody | reverts | missed | caught | caught | built in |
| 12-agent-coordination | paid before accepting | **paid too early** | missed | missed | caught | invariant |
| merchant-treasury | spending more than there is | reverts | missed | caught | caught | built in |

1. SMTChecker says that `hp + n` might overflow, which follows from `hp` having no limit, but not that `hp` can exceed 100. It is not counted.
2. SMTChecker could not decide the assertion, and says that it "might" fail. It proves the corrected contract, so the warning is informative.
3. Slither reports `arbitrary-send-eth`, on the payment to the winner. It says the same about a payment in the corrected contract, and nothing about the secret. By the script's rule this is a catch, because the function differs; it was read, and is not counted.

"Built in" means that the author of the Verum program states nothing for it.
The others need a statement from the author, as SMTChecker does.

**Four of the thirteen are harmless in Solidity 0.8**: checked arithmetic, and the check for division by zero, turn them into a revert.
Verum reports them earlier, but no money is at risk in either language.

Reports on the thirteen corrected contracts, which are all false alarms or matters of style:

| Tool | Reports |
|---|---|
| Slither, without `informational` and `optimization` | 7, in 6 contracts |
| SMTChecker, default targets | 1 |
| SMTChecker, all targets | 4 |
| SMTChecker, with property | 0 |

## Method

- [`contracts/`](contracts) has two contracts for each program, written by hand: `Bad.sol` with the mistake, and `Good.sol` without it. They differ only in the mistake, except in 05, where the correction is a commitment.
- A tool catches a mistake if it reports a check in a function of `Bad.sol`, and not the same of `Good.sol`. Otherwise a tool that complains about everything would catch everything. Each catch was then read, which removed two (notes 1 and 3).
- The lines that start with `//@` state the property, and are switched on for the last run only. Where Verum follows the money itself (06, 08), they include a variable that counts it, because `address(this).balance` can also grow by ether sent from outside.
- [`test/Mistakes.t.sol`](test/Mistakes.t.sol) runs both contracts, and shows that each mistake that compiles does what the table says.
- `contracts/control` is a textbook reentrancy bug, outside the thirteen. Slither reports it, so Slither was working.

Two settings were changed after the first results, both in SMTChecker's favour:

- It first checked the property together with all arithmetic, under its default limit, and could not decide 06. Asked only about the property, for up to 20 seconds, it decides it.
- The other runs got 5 seconds for each query. This caught nothing new, but reduced the reports on corrected contracts from 8 to 1 (default targets) and from 14 to 4 (all targets).

The first version of 06 used `bob == address(0)` for "nobody has played", and SMTChecker refuted the corrected contract by letting address zero play.
Both versions now have a flag.

## Limits

- **The choice of mistakes favours Verum.** They are the ones its playground was written to reject. Slither looks for other things, such as reentrancy and unchecked calls, and none of the thirteen is one of them. A fair test of Slither needs mistakes that somebody else chose.
- Mistakes that Verum misses are not here. The verifier does not notice when the rule for who may act is removed, unless an `assert` states it ([finding F10](../../evaluation/README.md#findings)).
- The contracts are small, and were written by an AI agent (Claude) that knew the tools and the mistakes. Writing the right property is easy when one knows the mistake.
- In 08 the contract has an `expire` that pays nobody, as in the Verum program. If it had no such function, there would be no place for the `assert`.
- Fuzzers, Halmos, Certora and Mythril were not tried.

## Reproducing it

```bash
uv venv --python 3.12 venv && uv pip install --python venv/bin/python slither-analyzer==0.11.6
SLITHER=venv/bin/slither scripts/check-verum-solidity-tools.py
scripts/check-verum-playground.sh    # the Verum side
```

The first script takes about 20 seconds, and fails if the reports are not those in [`results.json`](results.json).
SMTChecker's limits are in seconds, so a much slower computer could decide less.
It is not run in CI.
