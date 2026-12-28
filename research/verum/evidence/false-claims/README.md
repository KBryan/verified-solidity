# Evidence: random protocols whose claims are false

Recorded on 2026-12-28, with the compiler of `main` after 0.1.17 (`ae15db3`).
[The plan](../../../../specs/verum-false-claims.md) says why it was done.
This is the report of one experiment.

## Question and hypothesis

The [regression matrix](../../assurance/regression-matrix.md) has the false claims that somebody thought of.
**Does the verifier also refuse false claims that nobody chose, in programs with steps, time, loops, maps and secrets?**

The hypothesis is that it does.
One false proof refutes it.
Any number of refusals does not prove it.

A check that is always green says nothing.
So there is a second question: **would it notice the mistakes that the verifier is known to have had?**

## Method

[`scripts/check-verum-false-claims.py`](../../../../scripts/check-verum-false-claims.py), with the programs of [`scripts/verum_protocols.py`](../../../../scripts/verum_protocols.py).
Each seed gives one program, of four kinds in turn:

| Kind | What is random | Who says that a claim is false |
|---|---|---|
| `steps` | two or three steps, waits, and assertions about times and arguments | the reference interpreter |
| `invariants` | a loop whose invariant may contain `enforce` or `assert`, and what each function does to its state | the reference interpreter |
| `maps` | a loop with a map, and an invariant with `Map.reduce` | the reference interpreter |
| `secrets` | values computed from published ones, and `unknowable` about one of them | the way the program is made |

The interpreter makes 150 sequences of up to 8 calls, until a claim is false.
Then `reachc` must refuse *that claim*, and not only the program.
Only the first false claim of a run counts, because the verifier may assume a claim after it.

| Outcome | Means |
|---|---|
| `REFUSED` | the compiler shows that the claim can be false |
| `NOTHING_SEEN` | no false claim was found, so the program was not compiled, and shows nothing |
| `FALSE_PROOF` | the compiler proves the claim, or does not mention it |
| `UNDECIDED`, `INVALID_PROGRAM`, `INFRASTRUCTURE_FAILURE` | the solver gave up; the generator is wrong; a tool failed |

For the second question, the same programs were given to compilers that are known to be wrong:

- the releases 0.1.14 and 0.1.15, and 0.1.17 as it was before [#217](https://github.com/KBryan/verified-solidity/pull/217);
- `main` with one correction undone, by a patch in [`faults/`](faults). These three mistakes were corrected before the first release, so no release has them. Each patch was also given the regression programs: the only ones that it makes fail are those of its own correction.

| Patch | Undoes |
|---|---|
| [`reduce-order.patch`](faults/reduce-order.patch) | the proof that a `Map.reduce` does not depend on the order of the entries |
| [`map-capture.patch`](faults/map-capture.patch) | that a reduction is computed again when a loop variable in it changes |
| [`unknowable.patch`](faults/unknowable.patch) | that a participant knows what can be computed from known values. This is one part of that correction |

**The patches are for this experiment only.**
A compiler with one of them proves false claims.

## Toolchain

| | |
|---|---|
| Z3 | 4.12.5, with 5 seconds for each claim |
| solc | 0.8.26+commit.8a97fa7a |
| Python | 3.9.6 |
| Machine | Apple M5 Pro, macOS 26.6.2 on arm64 |

[`results.json`](results.json) has the digests of the binaries, the commit of the scripts, the digest and the outcome of each program, and the seeds of all false proofs.

## Results

### The compiler of `main`

Seeds 1 to 1000, in 70 seconds with ten programs at a time.
They give 973 different programs.

| | `steps` | `invariants` | `maps` | `secrets` | All |
|---|---|---|---|---|---|
| `REFUSED` | 196 | 144 | 180 | 250 | **770** |
| `NOTHING_SEEN` | 54 | 106 | 70 | 0 | 230 |
| `FALSE_PROOF` | 0 | 0 | 0 | 0 | **0** |
| Others | 0 | 0 | 0 | 0 | 0 |

### Compilers that are known to be wrong

Seeds 1 to 260.
Each cell has the false proofs, out of the programs in which a false claim was seen.

| Compiler | `steps` | `invariants` | `maps` | `secrets` |
|---|---|---|---|---|
| 0.1.14 | **15** of 46 | **20** of 39 | 0 of 48 | **13** of 65 |
| 0.1.15 | **15** of 46 | 0 of 39 | 0 of 48 | **13** of 65 |
| 0.1.17 | 0 of 46 | 0 of 39 | 0 of 48 | **13** of 65 |
| `reduce-order.patch` | 0 of 46 | 0 of 39 | **13** of 48 | 0 of 65 |
| `map-capture.patch` | 0 of 46 | 0 of 39 | **11** of 48 | 0 of 65 |
| `unknowable.patch` | 0 of 46 | 0 of 39 | 0 of 48 | **22** of 65 |
| `main` | 0 of 46 | 0 of 39 | 0 of 48 | 0 of 65 |

Each mistake is noticed, and only by the kind that is meant for it:

- `steps`: time was taken to pass one block at a time (0.1.14 and 0.1.15).
- `invariants`: a check in an invariant was not proved (0.1.14).
- `secrets`: a value that is computed twice was lost (up to 0.1.17). [A prototype of this check found it](../../../../specs/verum-false-claims.md#what-the-prototype-found).

### What was changed on the way

The first version of `maps` noticed `reduce-order` in 2 of 56 programs.
A program shows this mistake only if everything else in it is right, and few were.
Now the variable usually is what the reduction gives when the entry that is written comes last, and more reductions take the last entry.
So the generator was adjusted to a mistake that was known, and 13 of 48 says nothing about how well it would do with an unknown one.
No seed was left out, and `main` had no false proof with either version.

## Threats to validity

* **It finds mistakes like those it was made for.** The four kinds were chosen because of past faults. Only the one with `secrets` was new when it was found.
* **Shared parts.** The parser is common to the interpreter and the compiler, and both have the same authors. Where they misunderstand the language in the same way, nothing is noticed.
* **The rule is an argument, and not a proof.** On the run that was found, every earlier claim held, so a sound verifier cannot prove the claim. There is one exception that is known: the interpreter does not see the claim that a reduction does not depend on the order. A refusal of that counts as a refusal of the invariant that has the reduction.
* **Claims that are listed once.** `reachc` counts a claim that is the same as an earlier one, and does not list it. Then the program is compiled again without the claims that were listed. `main` never needed this; 0.1.14 and 0.1.15 did for three programs each. It could hide a mistake that shows only when both claims are there.
* **Programs that show nothing.** In 230 of 1000 no false claim was seen. Some may have one that needs other calls.
* **The seeds are not independent experiments**, and the kinds are narrow. No rate of mistakes can be given.
* **Not covered**: tokens, `within`, `fork`, several participants, `muldiv`, narrowing conversions, `Map.count`, arrays, seconds, Algorand, and programs in `.rsh`.
* **For `secrets`, only what follows from published values.** A leak through what a program does, or through a hash of a value that is easy to guess, is not made.
* **One machine.** Whether the solver decides in 5 seconds can differ on another.
* **The harness** can be wrong. `--self-test` plants faults, such as a compiler that accepts everything or that leaves out the right claim. They are the ones that somebody thought of.

## Conclusion

For these programs, no false claim was proved, and each of the six mistakes would have been noticed.
This does not show that the verifier is sound.

## To repeat it

```bash
scripts/check-verum-false-claims.py --self-test
scripts/check-verum-false-claims.py 1 1000 out
REACHC=/path/to/reachc-0.1.15/bin/reachc scripts/check-verum-false-claims.py 1 260 out-0.1.15   # exit 1
```

With a patch, in a copy of the repository that is only for this:

```bash
git worktree add ../faulty && cd ../faulty
git apply research/verum/evidence/false-claims/faults/reduce-order.patch
(cd hs && make expand && stack build reach:exe:reachc --fast)
cd - && REACHC=$(cd ../faulty/hs && stack path --local-install-root)/bin/reachc \
  scripts/check-verum-false-claims.py 1 260 out-reduce-order   # exit 1
```

If the generator is changed, the same seeds give other programs, and these numbers no longer apply.
