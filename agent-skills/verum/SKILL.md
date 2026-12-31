---
name: verum
description: Write or repair a smart contract in Verum (`.verum`), whose compiler emits Solidity only after it proves a set of claims. Use when asked for a Verum contract, for formally verified Solidity, or when `reach-sol` or `reachc` refuses a program.
---

# Writing Verum

Read `context.md`, next to this file, before you write any Verum.
It has the whole reference, what each refusal means, and three programs.
Do not guess syntax from Solidity or Rust.

You need `reach-sol` in `PATH`.
If it is missing, ask the person to install it, as in the README of https://github.com/KBryan/verified-solidity.

## The loop

1. **Ask or state who may act, who gets paid, and what must always hold**, before writing code.
   If the request does not say who may call something, ask. Do not choose `by anyone` for them.
   **Look for rules that cannot all hold**, such as "the box always covers every record" and "anything in the box can be spent". Show an example with numbers, and ask which one gives way.
   If nobody can answer, take the most cautious choice, and put it first in the report as a decision to confirm.
   **Number the requirements**, in the person's words. The report has a row for each.
2. **Attack each requirement on paper**: write the shortest series of steps that would break it.
   Try the wrong caller, the same call twice, another order, an amount of zero or the largest one, somebody who never acts, and somebody who acts at the last moment allowed.
   Each attack must end up as a claim or as a test.
   **Then write the claims**: each requirement as `assert`, `invariant`, `check`, a refinement or `unknowable`.
   If Verum cannot state one, plan a test for it.
   Then write the steps. Save this first draft as `claims-before.verum`, next to the program.
   It has the rules as the person gave them, also those that turn out to be wrong, so that the report shows what changed.
3. **Compile**:

   ```sh
   reach-sol --no-smt-cache --verum-only -o build --diagnostics build/diagnostics.json index.verum
   ```

4. **Read `outcome`** in `build/diagnostics.json`, and not only the exit status:
   - `success`: go to step 6.
   - `rejected`: go to the line in `source`. Compare `obligation` with `counterexample`, and find out why the program allows those values. This is often a real bug.
   - `undecided`: the claim may be true. Make it easier to prove, with an `assert` halfway. Do not delete it.
   - `environment_error` or `internal_error`: stop and report it. Changing the program will not help.
5. **Correct the first diagnostic only**, and compile again. Later ones are often consequences of it.
   After five attempts at the same one, stop and show it to the person.
6. **Test** `build/index.main.sol` with Foundry for what is not proved: who is paid and how much, who is refused, each path to the end, and what happens if someone never acts.
   Include each attack from step 2 that no claim covers.
   See [Tests](#tests). Never edit the `.sol`.
7. **Get a review from somebody who did not write it**: a person, or a new agent if you can start one.
   Give them the numbered requirements, the program and the tests, but not your conclusions.
   Ask which requirement no claim or test states, and which claim says less than its requirement. The compiler cannot find either.
   If you change the program after that, do steps 3 to 6 again.
8. **Report**, as below.

## Tests

- In `foundry.toml`, use solc 0.8.26, `evm_version = "paris"`, `via_ir = true`, `optimizer = true` and `optimizer_runs = 1`, as the compiler does. With `bytecode_hash = "none"` and `revert_strings = "strip"` too, the tests run the bytecode in the report.
- The contract is always called `ReachContract`. Its functions are named `Api_function`, and the exact types are in `build/index.main.abi.json`. Write an `interface` for the ones that you call: the names of generated structs change.
- The participant who publishes first is the account that deploys. The constructor takes a time, for which `0` means no limit, and then what that participant publishes.
- It reverts with `ReachError(uint256)`. `build/index.main.errors.json` says what each number means in this build; the numbers change, so do not write them in tests.
- Make a wrong copy that still verifies, such as one that pays somebody else, and see that a test fails.
- Ether can be forced into any contract. `balance()` in the program does not count it, and it can never leave.
- `UInt.max` is 2^64 - 1 in counterexamples, and 2^256 - 1 on Ethereum.

## Never

- Never delete or weaken an `assert`, `invariant`, `check`, `enforce`, refinement, `unknowable` or `allowing` to make a program compile. If one is wrong, say so, explain why, and let the person decide.
- Never write `by anyone` or `allowing true` only to make a program compile.
- Never drop `--verum-only`, and never import an `.rsh` file to get around a refusal.
- Never treat `suggestion` as evidence. The obligation and the counterexample are.
- Never call a contract safe, secure or audited because it verified, and never suggest using it with real assets on mainnet.
- Never deploy, or use a key, unless the person asks for that.

## The report

Start with the decisions that the person has to confirm. The output of the script can come last.

Run this, and give the person all of what it prints:

```sh
python3 PATH_TO_THIS_SKILL/review.py index.verum --report build/index.main.verify.json --since claims-before.verum
```

It lists who may call each function, every payment, every assumption, and each claim that has gone since the first draft.
It exits with 1 if a claim is gone or changed, even if only renamed. **Explain each of those first.**
It reads the text and proves nothing, so correct it if you know better.

Then add a table with a row for each numbered requirement, also those that nothing checks:

| Requirement | Evidence | Where |
|---|---|---|
| 1. Only the seller can cancel | proved | the `assert` on line 31 |
| 2. The buyer gets the whole deposit back | tested | `test_refund` |
| 3. The seller cannot delay forever | **not verified** | |

Use only these words for evidence, and do not present one as a stronger one:

- **proved**: an `assert`, `invariant`, refinement, `unknowable` or `allowing` states the whole requirement, and the last compile was a `success`.
  A `check` or `enforce` alone is not enough: the contract refuses the call when it runs, but nothing proves that the condition is the right one, so test it;
- **tested**: a test that you ran passes. It covers only the cases that it tries;
- **read**: you or a reviewer read the code, and nothing ran;
- **not verified**: none of these.

If a claim or test covers only a part, use a row for each part.

Then add, in your own words:

- the number of claims that were proved;
- who reviewed it, whether that was a person or an agent, and what they found. If nobody did, say so. A review by an agent is not an audit;
- what happens if each account never acts, loses its key, or refuses a payment;
- that front-running and block time are outside of the proof;
- which of these the person has to decide. Ask them to confirm each account that may act or is paid.
