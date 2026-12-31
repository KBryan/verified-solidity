# Verify Verum contracts on GitHub

This action installs a pinned release of `verumc`, proves your programs, and fails unless each report meets a policy.

```yaml
name: Verum
on: [push, pull_request]
permissions:
  contents: read
jobs:
  verify:
    runs-on: ubuntu-24.04
    steps:
      - uses: actions/checkout@v5
      - uses: KBryan/verified-solidity/action@COMMIT
        with:
          programs: |
            src/*.verum
```

Replace `COMMIT` with the full hash of a commit of this repository that you have looked at: a branch or a tag can be moved to other code.
It runs on Linux (x86-64) and macOS 15 or later (Apple silicon).
GitHub downloads this whole repository to use the action, which is about 110 MB.

## The policy

It passes only if, for each program:

- the compiler proved every claim, including those about arithmetic, and there was at least one;
- it ran with `--no-smt-cache`, so nothing rests on earlier answers of the solver;
- the report is from the version that was installed;
- `vr_assumptions` has nothing that you have not allowed.

A path or glob that matches no file fails too.
The job summary shows the number of claims, each assumption, and where money can get stuck.
The Solidity, ABI and report are in `build/` next to the program, for your tests and for `actions/upload-artifact`.

## Inputs

| Input | |
|---|---|
| `programs` | One path or glob on each line |
| `version` | The version of `verumc`. The default is the last in [`releases.txt`](releases.txt), which has a checksum for each version |
| `installer-sha256` | The checksum of `install.sh`, for a version that is not in that file. **Such a version can have accepted false claims, or emitted wrong contracts** |
| `allow-assumptions` | Assumptions that you have reviewed, such as `evmRead 0x100`, one on each line, as the summary shows them |
| `verum-only` | `false` lets a `.verum` program import `.rsh` files, where Verum's rules do not apply |

The output `version` is the version that was used.

## What a green check does not mean

It means that the claims in the report were proved.
It does not say that the right accounts may act, that money can leave, or anything about front-running, block time, or recipients that refuse a payment.
**Test the contract and have it reviewed, and do not hold real assets on mainnet with this yet**: see [what Verum guarantees](../docs/src/guide/verum-guarantees/index.md).

Whoever can change the workflow can remove the check, and a program with fewer claims has fewer to prove.
So review changes to both.
