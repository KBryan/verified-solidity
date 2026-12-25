# Fix: the verifier can prove false claims about branches and Map reductions

Status on 2026-12-25: **awaiting approval**. No compiler code is written in this branch.
The [ERC-20 vault](verum-erc20-vault.md) (branch `feat/verum-vault`) should wait for this.

This describes a flaw that can be exploited in deployed contracts, and the repository is public. This branch has not been pushed.

## Problem

Three faults, all on `main` at 635b415. A and B come from the first commit of this repository, so they are probably in Reach as well; I have not checked upstream.

### A. Arithmetic in a branch is assumed to be in range everywhere

```reach
const d = x >= y ? x - y : 0;
assert(x >= y, "FALSE");          // No failures!
```

`pathAddBound` in `hs/src/Reach/Verify/SMT.hs` declares each computed value and asserts that it equals its expression, and is between 0 and `UInt.max`.
It does so without the condition of the branch. So `x - y` is at least 0 even if the branch is not taken, and `x >= y` follows.
The same happens with `x + y` and `UInt.max`, in `.rsh` and `.verum`, with a ternary or an `if` inside a function.

### B. The optimizer moves arithmetic out of a branch

`floatIf` in `hs/src/Reach/Optimize.hs` turns a simple conditional into `v = x - y; d = c ? v : 0`.
The verifier reads the program after that, so the value has no branch left, and fixing A alone does not help.

### C. `Map.reduce` is assumed not to depend on order

After a write to `m[k]`, the verifier treats `k` as the last entry of the reduction. It may be any key, so that is right only if the order does not matter. Nothing checks that.

```reach
.invariant(m.reduce(0, (a, b) => b) == last)
...
assert(fromSome(m[this], last) == last);   // No failures! False with two accounts
```

### What it costs

I ran these on the EVM. Each program verified with no failures under `--sol`:

| Program | Proved | What happened |
|---|---|---|
| A bank that debits `old >= n ? old - n : 0`, with `assert(n <= old, "nobody takes more than they have")` | the assertion, and that transfers never exceed the balance | an account that had saved 1 wei withdrew the 100 of another |
| A token vault that lets anyone withdraw up to the total | that the accounts add up to the balance | the same, with tokens; the other account still showed 100 |
| A program that pays out by C's false fact | that nothing is left at the end | it ended with 99 of 100 wei inside |

**Who is affected**: a program is at risk if a conditional *expression*, or an `if` whose branches only compute values, contains `+`, `-` or `*`, and something outside that branch would be false without the range. C needs a `Map.reduce` with a function that depends on order; `sum`, `size`, `all` and `any` do not.
None of the 660 programs in this repository gets a different verdict with the fix below. So none relied on the faults, as far as the verifier can tell.

## Solution

1. **A**: assert the equation only under the conditions of its branch (`smtAssertCtxt`). The variable itself may keep its range: with no equation it is only an unknown number.
2. **B**: `floatIf` does not lift `+`, `-` or `*`. Comparisons and other operations that have a value for every input are still lifted.
3. **C**: where a reduction is proved, also prove that the order does not matter: `f(f(b, x), y) == f(f(b, y), x)` for all `b`, `x`, `y`. If that fails, or the solver answers `unknown`, the program is refused, with a message that says so.

## Contract

**Risk**: R3. This is the verifier. An error here voids every proof, and rule 2 also changes emitted code.

**Invariants**

- What is computed in a branch says nothing about a path that does not take it.
- A proof about a reduction holds for every order of the entries.
- No claim, theorem or test is weakened. Nothing becomes provable that was not.

**Refusals**: the programs above, and any reduction that the solver cannot show to be independent of order.

**Failure behaviour**: a solver `unknown` is a failure, as now.

**Cached answers**: the cache key must change, or not depend on this, so that an old answer is never reused. To check: the key is the query's text, which changes with A.

## Measurements

From a scratch build with all three rules, outside this branch:

- All 40 programs that I wrote for this get the right answer: every false one is refused, and the correct ones pass.
- Of the 660 programs in the repository, none changes its exit status or its failures. 23 have different Solidity, because of rule 2.
- `Map.reduce` costs more to prove: 267 theorems instead of 177 for the token vault, and 2.0 seconds instead of 1.4.

## Alternatives rejected

- **Fix only A.** The simplest example still passes, because of B.
- **Assume the range only if it was proved** (instead of B). It is the stricter rule, and I tried it: dozens of correct programs fail, among them `09-auction`. Ordinary `.rsh` compiles do not check arithmetic, and a payment is meant to be assumed not to overflow the balance.
- **Verify before optimizing.** The right design in the long run, but it changes every query.
- **Allow only `sum`, `size`, `all` and `any` instead of C.** Simpler, but it would refuse the vault's reduction.
- **Document it.** A verifier that proves false claims cannot be documented away.

## Still to examine

I found these three while writing one example, so there may be more. In this work I would also look at:

- `ceBounds` in `Optimize.hs`, which derives ranges and drops checks, for the same mistake;
- `/`, `%` and `muldiv` in a branch;
- the same faults in `DL_LocalSwitch`, that is `match`;
- entries of a `Map`, which the verifier does not know to be at most `UInt.max`. This is only incomplete, not unsound.

## Tests

- `hs/t/n`: each false program above, in `.rsh` and `.verum`, for `+`, `-` and `*`, with a ternary, an `if` and a `match`; the order-dependent reductions.
- `hs/t/y`: for each, a partner that is true, and that needs the range inside its branch.
- Remove each of the three rules in a scratch build: a test must fail.
- The three programs that lose money, in Foundry, to show that the claims are false.
- All 660 programs, before and after: verdicts, and every changed Solidity file reviewed.

## Decisions needed

1. **Do this before the vault?** I recommend yes. The vault's proof means little until then.
2. **How to disclose it.** I recommend a changelog entry and a warning on the guarantees page in the same PR as the fix, that ask people to compile again anything they have deployed. Until you decide, I will not push this branch or open an issue.
3. **One PR or two?** I recommend one: A without B looks fixed and is not.
