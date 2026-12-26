# Reproducing a verification report

Status on 2026-12-26.

`reachc --reproduce` verifies a program again from its `verify.json`, without the cache, and compares the two reports: every claim, the digest of what the solver was asked, the Solidity, the ABI and the bytecode.
[The guide](../../../docs/src/guide/verified-solidity/index.md) says how to use it, and [the specification](../../../specs/reproducible-verification-reports.md) why it is as it is.

**A reproduced report is not a proof certificate.**
The same compiler, Z3 and `solc` ran twice, so a mistake in one of them is reproduced as well.

## What was measured

With the released `reachc` 0.1.15 (`28e5b40`), Z3 4.12.5 and solc 0.8.26, on an Apple silicon Mac, and in a container with Ubuntu 22.04 for x86-64 on the same Mac.

| Reports made on | Repeated on | Programs | Result |
|---|---|---|---|
| macOS | macOS | every report of the playground: 31, of which 14 of programs that fail | all reproduced |
| macOS | Linux | the same 31 | all reproduced |
| Linux | macOS | `merchant-treasury` and its `rejected-overspend`, `09-auction`, `13-token-vault` | all reproduced |
| macOS | Linux | `verified-solidity-interop`, with a companion contract | reproduced |
| macOS | Linux | `erc1155-companion`, with an import and 9 companion files, and `--companion-check off` | reproduced |
| macOS | Linux | `verified-bank`, `sol-loop-aliasing` | reproduced |

For `rejected-overspend`, Linux and macOS found different counterexamples for the same failure.
That is noted, and is not a difference, because which one a solver finds proves nothing.

The check itself was tested with a report whose digest of the queries was changed, and with a report that was removed.
It noticed both.

## What keeps it so

- `ci.yml` makes the reports of the playground for each pull request, and reproduces them with [`check-reproduce.sh`](../../../scripts/check-reproduce.sh). That is on one platform, Linux.
- `release.yml` reproduces the reports of macOS on Linux, and those of Linux on macOS, before it makes a draft.

No report is kept in the repository.
It would be about one version of the compiler, so each change of the version or of what the solver is asked would need a new one, made on a Mac.

## Limits

- A claim that takes almost as long as the time limit can be proved on one computer and undecided on another. No program here comes close, so that was not seen.
- A program with a package that has to be installed was not tried on two platforms.
- The versions of the tools are compared, and not the tools themselves. A changed Z3 that gives the right version is not noticed.
- Linux ran in an emulator for this measurement. In `release.yml` it does not.

## Reproduce

```bash
scripts/check-verum-playground.sh out
scripts/check-reproduce.sh out
```

`out` can also be from another computer, if it has the same commit of this repository.
