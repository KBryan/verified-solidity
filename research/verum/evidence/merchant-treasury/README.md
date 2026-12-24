# Evidence: the write, reject, repair cycle on a merchant treasury

Recorded on 2026-12-22, with `reachc` built from the branch `feat/verum-agent-diagnostics`, Z3 4.12.5, solc 0.8.26 and forge 1.10.1 on macOS (arm64).

The recorded programs are kept as they were written.
Since 2026-12-24 an `api` must say who may call it, so they need `by anyone` and `by Merchant` to compile today.

## What was done

Two AI agents (Claude, run as Claude Code subagents without this project's conversation) worked in separate directories.
Each had the Verum guide and reference, and [`check.sh`](check.sh), which compiles the program and records the attempt.
The attempts below are what the script recorded, not what the agents reported.

1. **Generate.** The agent wrote a contract from [`REQUIREMENT.md`](generate/REQUIREMENT.md).
2. **Repair.** The agent was given a treasury that does not limit what the merchant spends, and the compiler's JSON, but was not told what was wrong.

| Step | Record | Outcome |
|---|---|---|
| Generate, attempt 1 | [`generate/attempt-01`](generate/attempt-01) | verified, 45 of 45 theorems |
| Repair, attempt 1 (the program as given) | [`repair/attempt-01`](repair/attempt-01) | rejected: `insufficient_balance` at `transfer amount to Merchant`; no Solidity emitted |
| Repair, attempt 2 | [`repair/attempt-02`](repair/attempt-02) | verified, 48 of 48 theorems |

The repair added one line, and kept the interface:

```diff
           checking {
             check(this == Merchant, "only the merchant")
+            check(amount <= treasury, "the treasury covers it")
           }
```

Both agents' contracts then passed the behavioural tests in `examples/verum/foundry-test` (`TreasuryTest`), with 2,000 fuzz runs each.
The tests check that spending succeeds exactly when the treasury holds enough, that others cannot spend, and that no funds are created or lost.

## What the agents reported, and what changed

The repairing agent found the bug from `source` and `label`, and used `suggestion` and `counterexample` to confirm it.
It also listed problems, which led to these changes in the compiler:

| Problem | Change |
|---|---|
| `obligation` was `data_id/419[0] <= netBalance/317`, so it had to work out which variable `data_id` was | it is now `amount <= netBalance`, and `amount` comes first in the counterexample |
| values were located at line 1, the version line | such locations are now `null` |
| `callStack` showed a call that the compiler made up, pointing at a correct `check` | such calls are left out |

The generating agent found that the reference said a `reduce` case has no `checking`, although `on api` cases do.
The reference and guide are corrected.

`repair/attempt-01/diagnostics.json` is the document the agent saw.
[`final/`](final) has the documents from the compiler with these changes.

## Reproducing it

The compiler's part is deterministic: compiling `index.verum` twice gave identical files.

```bash
scripts/check-verum-playground.sh out
shasum -a 256 out/merchant-treasury/*/*.main.*
```

| File | SHA-256 |
|---|---|
| `examples/verum/merchant-treasury/index.verum` | `62390f458796e6790aa9ae5bb9014516dec03beb23febea4907e5f8081df324a` |
| its `index.main.sol` | `c6bf188b020aa38d1f976af6b8698ac8f58443b2d4c9ad1229516f22cafb37be` |
| `examples/verum/merchant-treasury/corrected.verum` | `dbc72f1d2dc894b1aff2d1e75ca683d229a2280088ae7e5664f92ff9ef0e0602` |
| its `corrected.main.sol` | `10199a155aab48768d4dfa82d203a9c73d68c43ae6d4b3a1951b0047cabfb59f` |

The emitted source mentions the path the compiler was given, so compile it as the script does to get the same hash.
An agent's part is not deterministic; another run can differ.

## Limits of this evidence

- It is one run of each task, on a small and familiar kind of contract.
  It shows that the cycle works, not how often.
- The generated contract was right the first time, so the rejection and repair come from a mistake that was planted.
  No single agent wrote the bug and then fixed it.
- The agents were told not to read outside their directories, and said that they had not, but nothing enforced it.
  Their context included this repository's `CLAUDE.md` and file names.
- There was no comparison with Reach or Solidity.
