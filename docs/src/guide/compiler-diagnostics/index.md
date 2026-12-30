# {#guide-diagnostics} Compiler diagnostics as JSON

`reachc --diagnostics FILE` writes a JSON document that says whether the program compiled and verified, and describes every error.
It works for `.verum` and `.rsh` programs, and is meant for editors, continuous integration and AI agents.
The text that the compiler prints is unchanged.

```cmd
$ reachc --sol --diagnostics out.json index.verum
$ scripts/reach-sol -o out --diagnostics out.json index.verum
```

The compiler deletes an existing `FILE` before it starts, so a document always describes the latest run.
The exit status is 0 only if the program compiled and verified.

## {#guide-diagnostics-outcome} The outcome

Read `outcome` first:

| `outcome` | Meaning | What to do |
|---|---|---|
| `success` | It compiled, and every claim was proved | nothing |
| `rejected` | The program has an error, or the solver found a counterexample to a claim | change the program |
| `undecided` | The solver could neither prove nor refute at least one claim, and refuted none | simplify the claim, split it with `assert`, or raise `--verify-timeout` |
| `environment_error` | A tool the compiler needs is missing or failed | fix the installation, not the program |
| `internal_error` | The compiler itself failed | report it |

`verified` is `true` only if verification ran and proved everything.
A program with an undecided claim is not verified: the exit status is 1, and `--sol` emits no Solidity.

`apps` has one entry for each application that was verified, with the number of theorems that were `proved`, `failed` or `undecided`.
`omittedRepeats` counts the failures that are not listed because they repeat one that is.

## {#guide-diagnostics-example} An example

This is one entry of `diagnostics`, shortened, for a treasury that does not limit what the merchant spends:

```json
{ "category": "insufficient_balance",
  "status": "failed",
  "phase": "verification",
  "label": "balance sufficient for transfer",
  "source":
    { "file": "rejected-overspend.verum",
      "line": 28,
      "column": null,
      "excerpt": "transfer amount to Merchant" },
  "obligation": "amount <= netBalance",
  "counterexample":
    [ { "name": "amount", "value": "18446744073709551615", "source": { "line": 22 } },
      { "name": "netBalance", "value": "18446744073709551614", "source": { "line": 12 } } ],
  "suggestion": "Require the obligation before the transfer: ..." }
```

`netBalance` is the contract's balance of the network token.
In a loop, the invariant says how it relates to your own state.

## {#guide-diagnostics-fields} The fields of a diagnostic

| Field | Meaning |
|---|---|
| `severity` | `error` or `warning` |
| `phase` | the part of the compiler that reported it |
| `category` | what kind of problem it is; see below |
| `status` | `failed`: refuted, with a counterexample. `timeout` or `unknown`: the solver did not decide. `possible`: a warning about a program that verified, so no claim was refuted. `error`: not a question for the solver |
| `code` | the compiler's error code, such as `RE0088` |
| `message` | one sentence |
| `source` | the line to look at, with its text. For an error inside the standard library, the line that calls it |
| `callStack` | the calls that led there, innermost first |
| `theorem`, `label` | the kind of claim, and its message |
| `participantModel` | whether participants were assumed to be honest |
| `obligation` | the claim that must hold |
| `derivation` | how the values in the obligation were computed |
| `counterexample` | values for which the claim is false, named as in the program where possible |
| `solverReason` | why the solver gave up |
| `alternatives` | for a misspelled name, names that exist |
| `suggestion` | general advice for the category |
| `stuckFunds` | for `stuck_funds`, a list: the `currency` (`network`, or a token's name), the account that it `needs` (`null` if no step pays out), whether that is the `onlyPayer`, and the lines where the program `waitsAt` |
| `vacuous` | for `vacuous_proof`, a list of conditions that contradict what comes before them: the `source`, the `label`, the `cause` (`assume`, `enforce`, `require` or `invariant`) and the `participantModel` |

A field that does not apply is `null` or empty.
Three points matter when a program reads this:

- `counterexample` and `obligation` come from the solver and are specific to the program.
  `suggestion` is fixed text for the category; nothing has checked that following it fixes this program.
- `counterexample` is `null` unless the solver produced one.
  An undecided claim has none, and may still be true.
- `column` is `null` for Verum, except in errors from Verum's own syntax and rules, because later phases keep a program's lines but not its columns.

The values use the verifier's generic connector, whose largest `UInt` is 2^64 - 1.
That is why a counterexample can show 18446744073709551615 for a contract on Ethereum.

## {#guide-diagnostics-categories} Categories

| `category` | Problem |
|---|---|
| `insufficient_balance` | a transfer could exceed the balance |
| `funds_left_in_contract` | the program can end with funds in the contract |
| `arithmetic_overflow`, `arithmetic_underflow`, `division_by_zero` | an operation could have no exact result |
| `refinement_violation` | a value might not satisfy its refinement type |
| `invariant_not_established`, `invariant_not_preserved` | a loop invariant is false at the start, or after an iteration |
| `information_leak` | a participant could know something declared `unknowable` |
| `honest_requirement` | an honest participant could fail a `check` |
| `impossible_condition`, `when_not_analyzable` | a condition can never hold, or cannot be analyzed |
| `assertion` | an `assert` is false |
| `stuck_funds` | a warning: money can get stuck. It is not a proof, and the program still verifies; see @{seclink("RW0007")} |
| `vacuous_proof` | a warning: a step can never succeed, so what follows it was proved about nothing. The program still verifies; see @{seclink("RW0010")} |
| `verum_syntax_or_refusal`, `syntax`, `import`, `invalid_program` | the program is not well formed or well typed |
| `backend` | the program verified, but a connector could not compile it |
| `refused` | the options ask for something the compiler does not allow |
| `environment`, `internal_compiler_error` | not a problem with the program. `environment` can also be a warning, about a z3 or solc of another version; see @{seclink("RW0008")} |
| `warning`, `stopped`, `other` | a warning; compilation stopped early; anything else |

`schemaVersion` is `1.0`.
New fields and categories may be added within version 1, so ignore ones you do not know.
