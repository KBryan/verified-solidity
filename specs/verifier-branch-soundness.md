# Fix: the verifier can prove false claims about branches and Map reductions

Status on 2026-12-25: **approved**, with the recommendations under [Decisions](#decisions-needed).
The [ERC-20 vault](verum-erc20-vault.md) (branch `feat/verum-vault`) should wait for this.

This describes a flaw that can be exploited in deployed contracts. It is published with the fix, and not before.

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

After a write to `m[k]`, the verifier treats `k` as the last entry of the reduction. It may be any key, so that is right only if the order does not matter. The reference asks for that, but nothing checks it.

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

1. **A**: assert the range of the value only under the conditions of its branch (`smtAssertCtxt`), and its equation on every path. The variable is new, and its expression has some value for all arguments, so the equation alone only names that value and restricts no other variable. (Changed after the first version of this fix; see [Speed](#speed).)
2. **B**: `floatIf` does not lift an operation that is valid only for some inputs: `+`, `-`, `*`, `/`, `%`, `muldiv`, casts, `Bytes.fromUInt` and `BytesDyn.slice`. Comparisons and other operations that have a value for every input are still lifted.
3. **C**: where a reduction is proved, also prove that the order does not matter: `f(f(b, x), y) == f(f(b, y), x)` for all `b` and all entries `x` and `y` with different keys. If that fails, or the solver answers `unknown`, the program is refused, with a message that says so.

## Contract

**Risk**: R3. This is the verifier. An error here voids every proof, and rule 2 also changes emitted code.

**Invariants**

- What is computed in a branch says nothing about a path that does not take it.
- A proof about a reduction holds for every order of the entries.
- No claim, theorem or test is weakened. Nothing becomes provable that was not.

**Refusals**: the programs above, and any reduction that the solver cannot show to be independent of order.

**Failure behaviour**: a solver `unknown` is a failure, as now.

**Cached answers**: an old answer is never reused, because the key is a hash of the solver's version and of everything that was asserted, and that changes with A.

## Measurements

- None of the 660 programs in the repository changes its exit status or its failures.
- The Solidity of 22 changes. In 10 of them only generated names differ. In the other 12, a calculation stays inside its `if` instead of coming before it.
- The token vault takes 267 theorems instead of 177, and 2.0 seconds instead of 1.4.
- I took out each part of the fix, and ran the new tests:

| Taken out | Noticed by a test |
|---|---|
| Rule 1 | yes |
| Rule 2, all of it | yes |
| Rule 2 for `-`, for casts, for `+` | yes, each |
| Rule 2 for `*` and `muldiv` | **no** |
| Rule 3 | yes |
| Rule 3, that keys differ | yes, by a correct program that is then refused |

For `*` and `muldiv`, I found no program that needs rule 2: the claim that they do not overflow stays in the branch, and keeps them there. They are in the rule because nothing guarantees that.

### Speed

The first version of rule 1 did the reverse: the equation only on its branch, and the range on every path.
That is sound too, but then the solver can use a definition only where it has decided the branches around it, which is probably why it was slow.
On `examples/pq-authority-account/verifier.rsh`, which has thousands of nested conditionals, it was about 11 times slower:

| Compiler | Time | Theorems |
|---|---|---|
| Before this fix (635b415) | 3m59s | 254, no failures |
| First version of rule 1 (1ed9a0b) | 45m31s | 254, no failures |
| Rule 1 as it is now | 4m28s | 254, no failures |

I compiled all programs in the repository but this one with `--sol`, 1216 of them, with both versions of rule 1.
1214 have the same exit status, the same failures and the same Solidity; some failures show another counterexample.
The other two, `hs/t/y/array_groups.rsh` and `hs/t/y/pow.rsh`, took more than 200 seconds with both, so I stopped them. They pass as golden tests, without `--sol`.
With the range on every path again, `sol_only_branch_range` and `branch_range_veri` fail.

## Alternatives rejected

- **Fix only A.** The simplest example still passes, because of B.
- **Assume the range only if it was proved** (instead of B). It is the stricter rule, and I tried it: dozens of correct programs fail, among them `09-auction`. Ordinary `.rsh` compiles do not check arithmetic, and a payment is meant to be assumed not to overflow the balance.
- **Verify before optimizing.** The right design in the long run, but it changes every query.
- **Allow only `sum`, `size`, `all` and `any` instead of C.** Simpler, but it would refuse the vault's reduction.
- **Document it.** A verifier that proves false claims cannot be documented away.

## What else I examined

I found these three while writing one example, so I looked for more.

- **Casts** to a narrower integer, and `muldiv`, have fault B. `UInt(w)` in a branch proved that `w` fits. My first fix, for `+`, `-` and `*` only, missed the cast. So rule 2 now covers every operation that has a condition.
- **`match`** has fault A. Rule 1 covers it.
- **`/` and `%`** do not have it: the solver gives `x / 0` some value, which is allowed to be in range. Rule 2 covers them anyway, so that nobody has to work out which operations are safe.
- **`uintBounds` in `Optimize.hs`**, which decides comparisons from ranges, does not have it. It derives a range from the operands, and never the reverse.
- **The optimizer moves array reads out of a branch.** That proves nothing false. But on Algorand `i < 3 ? a[i] : 7` fails when `i` is 9, instead of giving 7. This is a separate bug, for its own PR. (Fixed since, in #205. It affected Ethereum too.)

**A true program can now fail.** The verifier does not assume that a published value is at most `UInt.max`, which the tutorial says. Fault A sometimes supplied that by accident: with `x <= UInt.max - y ? x + y : UInt.max`, the claim that the result is at least `x` now needs `check(x <= UInt.max)`.
To assume the bound would be sound, and more convenient. It would also make more programs provable, which this fix must not do, so I left it out.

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
