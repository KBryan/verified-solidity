# {#guide-verified-solidity} Verified Solidity output

Reach can act as a standalone "verified Solidity" compiler for Ethereum developers.
In this workflow you author your contract as a Reach program, the compiler formally verifies it with Z3, and — only if verification passes — it emits a self-contained Solidity source file, its ABI, and a machine-readable verification report.
The output drops into standard Ethereum tooling (Foundry, Hardhat, ethers, viem) with no dependency on Reach's JavaScript runtime, Docker images, or the Algorand toolchain.

To be clear about the authoring model: you write Reach, not raw Solidity.
The verification runs on Reach's optimized intermediate representation; Solidity is the verified _output_.
Reach does not verify arbitrary standalone Solidity.
However, hand-written companion contracts referenced from a Reach program via `ContractCode` do get analyzed with solc's SMTChecker; see [the interop guide](##guide-verified-solidity-interop).

## Compiling

Run the `sol` subcommand of the `reach` command-line tool:

```cmd
$ reach sol index.rsh
```

This is equivalent to invoking the compiler directly with the `--sol` flag:

```cmd
$ reachc --sol -o build index.rsh
```

The `scripts/reach-sol` wrapper does the same and additionally checks that `z3` and `solc` are on your `PATH` at the versions pinned in the repository's `DEPS` file.

In this mode the compiler forces the Ethereum connector regardless of the source's `connectors` option (it is an error if the source explicitly excludes `ETH`), skips the JavaScript backend, and never invokes the Algorand toolchain.
Because verification runs before code generation and a failure aborts compilation, the emitted Solidity is verified-or-absent by construction.
For the same reason, `--sol` refuses to run when verification has been disabled via the environment.

`--sol` also always verifies arithmetic: every addition, subtraction, multiplication, division, and modulus is proven free of overflow, wraparound, and division by zero.
This is the `verifyArithmetic` option, which is off by default in ordinary compiles; under `--sol` it is forced on, and `setOptions({ verifyArithmetic: false })` has no effect.
A program whose arithmetic might overflow therefore fails to compile under `--sol`, with a counterexample.

## The four artifacts

A successful compile writes exactly four files into the output directory:

+ `<src>.<app>.sol` — the self-contained Solidity source for your contract.
+ `<src>.<app>.abi.json` — the contract ABI, ready for ethers, viem, or `forge`.
+ `<src>.<app>.errors.json` — what each number in a `ReachError` means ([below](##guide-verified-solidity-errors)).
+ `<src>.<app>.verify.json` — the verification report.

A failing compile exits nonzero, prints the usual counterexample ("Violation Witness") output, still writes `verify.json` (with `"vr_verified": false`) so CI can inspect the failure, and leaves no `.sol` behind.

Every compile first removes the `verify.json` that an earlier one left for the same app, also without `--sol`, so a report is never about an older program than the last one that was compiled.
With `--sol`, it removes the other artifacts too.
It does the same for an app that this one deployed in the earlier compile.
If the compiler is killed, there can be a `.sol` without a `verify.json`; do not use it.

A contract that is over Ethereum's limits on the size of code fails too, with @{seclink("RETH0002")}, because nobody could deploy it.
In that case there is no `verify.json` either.
`--allow-oversized` accepts it, for a network with a higher limit, and `vr_options` records that.

## The verification report

`verify.json` is a stable, machine-readable summary of what the verifier checked:

+ `vr_verified` — whether every theorem was proven, and no companion contract was refused.
+ `vr_deployedBy` — the app that was being compiled when it needed this one, to deploy it with `{!rsh} new Contract`.
  It is `null` if this app was compiled for itself.
  Reports made by 0.1.15 do not have this field.
+ `vr_deploys` — each app of the program that this one deploys, itself or through another one.
  `vr_verified` and `vr_solidity` are not about them: each has a `verify.json` of its own, so read that too.
  `unproven` lists the companion contracts of that app for which some property is not proven, which `--companion-check=warn` accepts.
  With `--companion-check=off` nothing is analyzed, so it is empty.
  Reports made by 0.1.16 and before do not have this field.
+ `vr_verifyArithmetic` — whether arithmetic safety was among the proven theorems (always `true` under `--sol`).
+ `vr_theoremCount`, `vr_succeeded`, `vr_failed`, `vr_timedOut`, `vr_omittedRepeats` — theorem counts.
+ `vr_modes` — one entry per honesty mode checked (e.g. "ALL participants are honest", "NO participants are honest"), each with its failure count.
+ `vr_failures` — one entry per failure, with the theorem kind, source location, optional message, a timeout flag, and the full counterexample witness text.
+ `vr_obligations` — every claim that was counted, also those that were proven, with its `kind`, `message`, place (`at`) and `mode`.
  `status` is `proved`, `failed` or `undecided`, which means that the solver gave up.
  `by` says what settled it:
  `solver` is the SMT solver in this run, and `cache` is an answer that it gave before.
  `weaker-mode` means that it was proven with nobody honest, so it also holds with everybody honest.
  `knowledge` is the search for who can learn a value, for `{!rsh} unknowable`.
  `simplification` means that the compiler found it to be true and asked no solver; these have no place yet, so `at` is `null`.
  Claims that agree in all of this are one entry with a `count`, and the counts add up to `vr_succeeded`, `vr_failed` and `vr_timedOut`.
+ `vr_queries` — the `sha256` of everything that the solver was asked.
  Two reports with the same digest are about the same questions, even if messages and places cannot show that.
  It does not depend on the time limit or the directory, and it does not show that the questions are the right ones.
+ `vr_networkAssumptions` — payments of the network token, which the verifier assumes never make the contract's balance exceed `UInt.max`.
  Its supply makes that true, so unlike those in `vr_assumptions` they need no review.
+ `vr_compiler` — the compiler that made the report: its `name`, `version` and `commit`.
  If a version turns out to have proved something false, this finds the reports it made.
  `commit` is `null` unless the compiler is a release, because only a release is certain of it.
  Reports made by versions before 0.1.14 do not have this field.
+ `vr_solver` — the `name` and `version` of the SMT solver, as reported by the solver that ran.
  It is `null` if none was started.
  It does not describe solc's SMTChecker, which analyzes companion contracts; `vr_solidity` gives that version.
+ `vr_cache` — how far the result rests on cached solver answers: `enabled`, `hits` and `misses`.
  The compiler consults its cache only for a query that a quick attempt leaves undecided.
  A hit is such a query answered from the cache, and a miss is one the solver had to answer again.
  Queries decided quickly count as neither, so both are often 0.
  They count the solver's queries, over every honesty mode, and not theorems.
+ `vr_stuckFunds` — places where money can get stuck, as warning @{seclink("RW0007")} describes.
  It is not a proof, and `vr_verified` does not depend on it.
  It is `[]` if the compiler found none, which does not mean that there are none, and `null` if the program did not verify.
  Each entry has `sf_currency` (`"network"`, or the token's name), `sf_needs` (the account without which nothing is paid out, or `null` if no step pays out), `sf_onlyPayer` (whether nobody else pays in) and `sf_at` (where the program waits).
+ `vr_vacuous` — conditions that contradict what comes before them, as warning @{seclink("RW0010")} describes.
  What follows such a condition was proved about something that cannot happen.
  `vr_verified` does not depend on it.
  It is `[]` if the compiler found none, which is not a proof that every step can succeed, and `null` if the program did not verify or the search did not finish.
  Each entry has `at`, `label` (the condition's message, or `null`), `cause` (`assume`, `enforce`, `require` or `invariant`) and `mode` (the connector, and who is honest).
+ `vr_vacuousUndecided` — on how many paths the solver could not say whether they are possible, or `null` where `vr_vacuous` is.
+ `vr_schemaVersion` — the version of this format, now `"1.0"`.
  A new field does not change it; renaming or removing a field, or changing what one means, does.
  Reports without it were made by 0.1.14 or older, and do not have the fields below.
+ `vr_inputs` — each file that the program was compiled from, with its `path`, its `sha256` and its `role`: `source`, `import`, `package` or `companion`.
  A path starts at the program's folder, and a package is named by its commit.
  A file that a companion contract imports is listed too.
+ `vr_options` — the options that can change the result, such as `verifyTimeout`, in milliseconds.
  `source` is the path to the program from the working directory, or `null` if the program is outside it.
  `exports` is `null` if none was named, which means all.
+ `vr_solc` — the `version` of `solc` that compiled the contract, and the `settings` that worked.
  If `solc` cannot compile a contract with the first settings, the compiler tries others.
  It is `null` if the program did not verify.
+ `vr_outputs` — `files`, with the `sha256` of each other file in the output directory, and the `sha256` of the `creationCode`.
  It is `null` if the program did not verify, or was compiled without `--sol`.

`creationCode` is what the compiler got from `solc` with `vr_solc.settings`.
If you compile the Solidity with other settings, as Foundry does by default, you get other bytecode.
The comments in the Solidity have the path of the program, so its digest changes with the directory you compile from; that of the creation code does not.

[`verify.schema.json`](https://github.com/KBryan/verified-solidity/blob/main/docs/src/guide/verified-solidity/verify.schema.json) is a [JSON Schema](https://json-schema.org) that describes every field, for tools that read reports.
The compiler's tests check the reports that they make against it.
It allows fields that it does not describe, because a later compiler can add some, so ignore a field that you do not know.
It does not describe reports made by 0.1.14 or older.
A report that matches it has the right form, which does not mean that it is true.

A digest shows which files a report is about.
It does not show that the report is true: anyone can edit one, and only [verifying again](##guide-verified-solidity-reproduce) tells.

The first compile of a program fills the cache and the next one uses it, so `vr_cache` can differ between two reports about the same source.
Do not compare reports byte for byte.

A minimal CI gate looks like:

```cmd
$ python3 -c "import json; d = json.load(open('build/index.main.verify.json')); assert d['vr_verified'] and d['vr_verifyArithmetic'] and d['vr_theoremCount'] > 0"
```

## {#guide-verified-solidity-reproduce} Verifying again from a report

`reachc --reproduce` reads a report, verifies the program again, and says whether the result is the same:

```cmd
$ reachc --reproduce build/index.main.verify.json
reproduced: verified, 49 claims
```

Run it from the folder that the program was compiled from, or name that folder with `--root DIR`.
`scripts/reach-sol --reproduce` does the same.
`-o DIR` also writes the outcome to `reproduction.json` in that folder.

It first compares the digests of the files and the versions of `reachc`, `z3` and `solc` with those in the report.
Then it runs the same `reachc` in a temporary folder, with the options in the report and without the cache, and compares the two reports.

| Exit | Outcome | Meaning |
|---|---|---|
| 0 | `reproduced` | The result is the same |
| 1 | `different` | It ran, and each difference is named |
| 2 | `not-compared` | It could not tell: for example, a file has changed, a tool has another version, or the report is too old |

+ **`reproduced` does not mean verified.**
  The report of a program that fails can be reproduced too, so read the rest of the line: `reproduced: not verified, 47 claims (3 failed)`.
+ `not-compared` says nothing about the report.
+ If a claim was `proved` and is now `undecided`, the solver gave up, for example on a slower computer.
  That is `different`, and it does not say that the claim is false.
+ The report can be from another platform.
  Before each release, reports made on macOS are reproduced on Linux, and the other way around.
+ Which counterexample the solver found, how far the cache was used and the number of threads can differ.
+ It compares with the digests in the report, and does not look at the Solidity next to it.
  To know that a file is the one that the report is about, compare its SHA-256 with the one in `vr_outputs`.
+ Only files below the root are read.
  If a program uses a companion contract in another folder, such as `../Vault.sol`, compile it from a folder that has both.
+ Nothing is written to the program's folder, and nothing is downloaded.
  Packages have to be installed already.
+ If the program was compiled from outside its folder, name that folder with `--root`.
  The Solidity has the path in it, so that file and `errors.json` are not compared then, and the outcome says so.

A result that others can reproduce is still not a proof that a small independent program could check.
It relies on the compiler, Z3 and `solc`, and a mistake in one of them is reproduced as well.
The report can come from anyone, but it compiles the program that you have, which is as safe as compiling it in any other way.

A cached answer is trusted, so anyone who can write to the cache can make a false claim pass.
For a release, verify without it, and have the gate require that:

```cmd
$ reach sol --no-smt-cache index.verum
$ python3 -c "import json; d = json.load(open('build/index.main.verify.json')); assert d['vr_verified'] and d['vr_verifyArithmetic'] and d['vr_theoremCount'] > 0 and not d['vr_cache']['enabled']"
```

## {#guide-verified-solidity-errors} The table of errors

When the contract refuses a call, it reverts with `ReachError(uint256)`: a number and not your message, which keeps the contract small.
`errors.json` says what each number means:

```json
{
  "schemaVersion": "1.0",
  "compiler": { "name": "verumc", "version": "0.1.22" },
  "sol": { "file": "index.main.sol", "sha256": "…" },
  "error": "ReachError(uint256)",
  "errors": [
    {
      "number": 17,
      "message": "not enough stock",
      "source": {
        "file": "index.verum",
        "line": 25,
        "column": null,
        "excerpt": "checking { check(quantity <= left, \"not enough stock\") }"
      },
      "callStack": [ … ]
    },
    …
  ]
}
```

+ `sol` identifies the build.
  **The numbers change when the program or the compiler does**, so use a table only with the contract from the same compile.
  `sha256` is the hash of the `.sol` file.
+ `message` is the message of your `check` or `require`, or the compiler's own, such as `state check` (the program is not at this step), `timeout check` (too early or too late) or `verify network token pay amount` (the caller sent the wrong amount).
  It is `null` if your `check` has no message.
+ `source` is the line of your program.
  For a check inside the standard library, it is the line that calls it.
  It is `null` for a check that belongs to no line, such as `this contract does not take ETH now`.
  `column` is `null` in Verum programs.
+ `callStack` has the calls that lead there, as in the [compiler's diagnostics](##guide-diagnostics).

To look up a number:

```cmd
$ jq '.errors[] | select(.number == 17)' build/index.main.errors.json
```

Not every revert is in the table.
A token that returns `false` makes the contract revert without a number.
If a contract or token that yours calls reverts with data, yours reverts with the same data, so if that one is also generated by Reach, **the number is from its table and not from yours**.

`{!cmd} reach compile` does not write this table, and Algorand contracts have no such numbers.

## Compatibility

The emitted Solidity is compiled and checked with the pinned `solc` (see `DEPS`) using `evmVersion: paris`.
The `paris` pin means the generated contract avoids the `PUSH0` opcode, so it deploys on pre-Shanghai chains and alt-EVM networks as well as current Ethereum mainnet.
When consuming the `.sol` with your own tooling, configure the same EVM target (for example `evm_version = "paris"` in `foundry.toml`).

See `examples/verified-solidity/` in the repository for an end-to-end example that compiles a Reach program and deploys the emitted contract under Foundry.

## Future work

A true Solidity frontend — parsing existing `.sol` files into Reach's verified intermediate representation — is a research-scale project and out of scope.
Other planned directions include SARIF output for the verification report and analogous single-connector output modes for other networks.
