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
2. **Write the claims first**: each requirement as `assert`, `invariant`, `check`, a refinement or `unknowable`.
   Then write the steps. Save this first draft as `claims-before.verum`, outside of the build.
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
   Use solc 0.8.26, `evm_version = "paris"`, `via_ir = true` and the optimizer. Never edit the `.sol`.
7. **Report**, as below.

## Never

- Never delete or weaken an `assert`, `invariant`, `check`, `enforce`, refinement, `unknowable` or `allowing` to make a program compile. If one is wrong, say so, explain why, and let the person decide.
- Never write `by anyone` or `allowing true` only to make a program compile.
- Never drop `--verum-only`, and never import an `.rsh` file to get around a refusal.
- Never treat `suggestion` as evidence. The obligation and the counterexample are.
- Never call a contract safe, secure or audited because it verified, and never suggest using it with real assets on mainnet.
- Never deploy, or use a key, unless the person asks for that.

## The report

Run this, and give the person all of what it prints:

```sh
python3 PATH_TO_THIS_SKILL/review.py index.verum --report build/index.main.verify.json --since claims-before.verum
```

It lists who may call each function, every payment, every assumption, and each claim that has gone since the first draft.
**If it says that a claim is gone, explain that one first.**
It reads the text and proves nothing, so correct it if you know better.

Then add, in your own words:

- what was proved, and the number of claims;
- what the tests check, and what nothing checks;
- what happens if each account never acts, loses its key, or refuses a payment;
- that front-running and block time are outside of the proof;
- which of these the person has to decide. Ask them to confirm each account that may act or is paid.
