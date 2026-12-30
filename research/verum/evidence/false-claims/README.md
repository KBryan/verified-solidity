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
If a call makes an invariant false, it must be refused after a call, and not only at the start.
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

Seeds 1 to 1000, in 73 seconds with ten programs at a time.
They give 971 different programs.

| | `steps` | `invariants` | `maps` | `secrets` | All |
|---|---|---|---|---|---|
| `REFUSED` | 196 | 147 | 214 | 250 | **807** |
| `NOTHING_SEEN` | 54 | 103 | 36 | 0 | 193 |
| `FALSE_PROOF` | 0 | 0 | 0 | 0 | **0** |
| Others | 0 | 0 | 0 | 0 | 0 |

### Compilers that are known to be wrong

Seeds 1 to 260.
Each cell has the false proofs, out of the programs in which a false claim was seen.

| Compiler | `steps` | `invariants` | `maps` | `secrets` |
|---|---|---|---|---|
| 0.1.14 | **16** of 46 | **20** of 38 | 0 of 56 | **13** of 65 |
| 0.1.15 | **16** of 46 | 0 of 38 | 0 of 56 | **13** of 65 |
| 0.1.17 | 0 of 46 | 0 of 38 | 0 of 56 | **13** of 65 |
| `reduce-order.patch` | 0 of 46 | 0 of 38 | **19** of 56 | 0 of 65 |
| `map-capture.patch` | 0 of 46 | 0 of 38 | **20** of 56 | 0 of 65 |
| `unknowable.patch` | 0 of 46 | 0 of 38 | 0 of 56 | **22** of 65 |
| `main` | 0 of 46 | 0 of 38 | 0 of 56 | 0 of 65 |

Each mistake is noticed, and only by the kind that is meant for it:

- `steps`: time was taken to pass one block at a time (0.1.14 and 0.1.15).
- `invariants`: a check in an invariant was not proved (0.1.14).
- `secrets`: a value that is computed twice was lost (up to 0.1.17). [A prototype of this check found it](../../../../specs/verum-false-claims.md#what-the-prototype-found).

### What was changed on the way

**The generator.**
The first version of `maps` noticed `reduce-order` in 2 of 56 programs.
A program shows this mistake only if everything else in it is right, and few were.
Now most are, and more reductions take the last entry.
So the generator was adjusted to a mistake that was known, and 19 of 56 says nothing about how well it would do with an unknown one.

**The judge.**
A reviewer, a language model that had not written the script and was asked to break it, found three ways in which a false proof was reported as `REFUSED`.
Each was reproduced, corrected, and is in the self-test:

- `reachc` does not list a claim that is the same as an earlier one. The program was then compiled again without the claims that were listed, but the false proof could rest on them. This hid the false proof of seed 24 in 0.1.14 and 0.1.15. Now they are made checks, so that they can still be assumed.
- An invariant counted as refused if it was refused at the start of the loop, although a call made it false.
- A refusal for the order of the entries counted when the map had only one.

Also, several functions often broke the same invariant, so that a refusal for one could hide a false proof for another.
Now mostly one function alone can.

The numbers above are from after these changes.
`main` had no false proof with any version, and no seed was left out.

## Threats to validity

* **It finds mistakes like those it was made for.** The four kinds were chosen because of past faults. Only the one with `secrets` was new when it was found.
* **Shared parts.** The parser is common to the interpreter and the compiler, and both have the same authors. Where they misunderstand the language in the same way, nothing is noticed.
* **The rule is an argument, and not a proof.** On the run that was found, every earlier claim held, so a sound verifier cannot prove the claim. There is one exception that is known: the interpreter does not see the claim that a reduction does not depend on the order. If the map had two entries, a refusal of that counts as a refusal of the invariant that has the reduction.
* **Claims that are listed once.** `reachc` counts a claim that is the same as an earlier one, and does not list it. Then the program is compiled again, with the assertions that were listed as checks. `main` never needed this; 0.1.14 and 0.1.15 did for three programs each, and all were false proofs. If the same claim is in an invariant too, this could be a false alarm.
* **An invariant is one line, and has a proof for each function.** If two functions break it, the script does not see which one was refused. About one loop in five is made so that this can happen.
* **An `assert` in a function that an invariant calls has to hold at the start and after each call.** `reachc` reports it with the same category, label and line for each of them, so the script does not see where it was refused. A refusal at the start would hide a false proof after a call. The invariants are made to hold at the start, so a sound verifier has nothing to refuse there.
* **Programs that show nothing.** In 193 of 1000 no false claim was seen. Some may have one that needs other calls.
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
