# Protocol, fixed before any contract was read or any tool was run

Written on 2026-12-23, knowing only the README, the category names, the counts, and the lengths of the contracts.

## Population

[SmartBugs Curated](https://github.com/smartbugs/smartbugs-curated) at `230e649123477eff332742a59a1c7cc6dc286cab`: 143 Solidity contracts, with the lines and categories (DASP) of their vulnerabilities, labelled by its authors.

## Slither

Slither 0.11.6 runs on all 143, with the compiler version that `vulnerabilities.json` gives.
A label is **caught** if a detector of low impact or higher, and that is about the label's category, reports an element that includes the labelled line.
The detectors for each category are listed in the script, chosen from Slither's documentation and not from its results.

SMTChecker is not run: these contracts need solc 0.4, whose SMTChecker is an early experiment.

## Verum

A sample is ported by hand: in each category, the contracts of at most 150 non-blank lines, ordered by the SHA-256 of their path, and the first two (one where there is only one).
No contract is replaced because it is hard to port or because of its result.

Each port keeps the contract's purpose and its mistake, as far as Verum can say it, and gets one outcome:

| Outcome | Meaning |
|---|---|
| impossible | the mistake cannot be written in Verum; the port has the same purpose without it |
| rejected | the port with the mistake is refused, and its author stated no property about it |
| rejected if stated | the port with the mistake verifies, and is refused once the property is stated |
| accepted | the port with the mistake verifies, and no property that Verum can state refuses it |
| not expressible | Verum cannot express the contract's purpose, so nothing is learned about the mistake |

- "Impossible" needs a reason that can be checked: a refusal by the compiler, or the generated code.
- A corrected port must verify, or "rejected" could mean that Verum rejects everything.
- If the port of a mistake verifies, it counts against Verum, even if the mistake would be easy to avoid.
- If the label itself seems wrong, the label is kept, and the doubt is recorded.
