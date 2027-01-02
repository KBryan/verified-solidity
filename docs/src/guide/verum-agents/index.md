# {#guide-verum-agents} Writing Verum with an AI agent

This page is for an AI agent that writes [Verum](##guide-verum), and for people who set one up.
[One file](https://kbryan.github.io/verified-solidity/verum-context.md) has this page, the [reference](##guide-verum-reference), the error index and three examples.
[A skill](@{REPO}/tree/main/agent-skills/verum) has the same file, with instructions for the agent and a script that lists what a person must review.
For Claude Code, copy its folder to `.claude/skills/verum` in your project.

## The cycle

1. Write the requirement as `check`, `assert`, `invariant` and `unknowable` before the steps that must satisfy it.
1. Compile:

   ```cmd
   $ verumc --sol --no-smt-cache --verum-only -o out --diagnostics out.json index.verum
   ```

1. Read `outcome` in `out.json`, not only the exit status.
   - `success`: go to the last step.
   - `rejected`: go to the line in `source`.
     Compare `obligation` with `counterexample`, and find the reason the program allows those values.
   - `undecided`: the claim may be true.
     Make it easier to prove; do not delete it.
   - `environment_error` or `internal_error`: stop and report it.
     Changing the program will not help.
1. Fix the first diagnostic and compile again, since later ones are often consequences of it.
1. Test the emitted contract for what the verifier does not prove.

The fields are described in @{seclink("guide-diagnostics")}.

## Rules

- Never delete or weaken an `assert`, `invariant`, refinement or `unknowable` to make a program compile.
  If one is wrong, say so and explain why.
- Do not import an `.rsh` module to get around a refusal, and do not drop `--verum-only`, which refuses such an import.
- Prefer `check` where a value is received.
  It refuses the call when it runs, and the proofs can rely on it afterwards.
- Treat `suggestion` as general advice.
  The obligation and the counterexample are the evidence.
- Do not report a contract as safe because it verified.
  Say what was proved, and what was not.

## Before you finish

The verifier will not notice if these are missing or wrong:

- Who may call each `api`?
  Declare it `by P`, or `by rule` with `allowing this == ...` on each function.
  Never write `by anyone` or `allowing true` only to make the program compile.
  A rule that decides on the caller with an argument of the call, such as `this == who`, is refused: the caller chooses the arguments.
- Who takes each participant's first step?
  Anyone can, except for the one who deploys, unless a step before it writes `P.set(addr)`.
- Can each participant stop responding?
  Add `within ... else ...`.
- Can everyone who is owed money get it?
- Does a payment to one account block the others if that account refuses it?
  Let each collect their own, as in `examples/verum/14-pull-auction`.
- Is each secret committed to before it matters, with an `unknowable`?

@{seclink("guide-verum-guarantees")} explains why.

## Patterns that verify

| Error | Usual fix |
|---|---|
| adding to a total could overflow | `check(amount <= UInt.max - total)` in `checking` |
| `sub wraparound` at `within absoluteTime(deadline)` | `check(deadline <= UInt.max)` when the deadline is published |
| `balance sufficient for transfer` in a loop | `invariant balance() == total`, and `check(amount <= total)` |
| an account could overflow, or is not covered by the balance | state that [the accounts add up](##vsp-map-invariants) to the total |
| dividing by a number of entries that could be 0 | `invariant Map.count(m, f) == n`, as in `examples/verum/11-village-granary` |
| `mul overflow` at `muldiv(a, b, c)` | `check(b == 0 or a <= UInt.max / b)`: the product must fit, not only the result |
| `sub wraparound` at `relativeTime` or `relativeSecs` | compute the deadline in the step before, `enforce` that the sum fits, and use `absoluteTime` |
| `add overflow` at `thisConsensusTime() + n` | `enforce(thisConsensusTime() <= UInt.max - n)` before it |
| the average or a share overflows | subtract before dividing: `a + (b - a) / 2` |

Complete programs, each with a rejected variant, are in [`examples/verum`](@{REPO}/tree/main/examples/verum).
