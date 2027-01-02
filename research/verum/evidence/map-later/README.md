# Evidence: a loop or a view that used an old value of a `Map`

Recorded on 2027-01-02.
This is the report of one correction.
Its starting point was `main` at `9da8261`, after 0.1.24.

## Question

A loop body runs many times, and a view runs whenever somebody calls it.
**When such code reads a `Map`, does it get what the map holds then?**

## Finding

It did not, if the same entry was read or written before the loop, or before the view was set.
"The same entry" is one with the same key in the program, such as `m[Owner]`.
A read with another key, such as `m[this]`, was not affected.

| Where the entry is read | What the contract did in 0.1.24 | What the verifier did in 0.1.24 |
|---|---|---|
| in a loop that writes the map, or after it | used the value from before the loop, each time | took it to be that value, also in an invariant |
| in a view | always gave the value from where the view was set | the same |
| in a view, with another key | read the map, as it should | proved the claims in the view only for the map as it was where the view was set |

So in the first two rows, the contract did not do what the program says, and the verifier did not notice, because it was given the same wrong program.
It proved false claims:

| Program | Claims | Released 0.1.24 | Now |
|---|---|---|---|
| [`verum_map_loop.verum`](../../../../hs/t/n/verum_map_loop.verum) | an entry that each call changes never changes | `Checked 27 theorems; No failures!` | each of the 3 claims is refused |
| [`verum_map_view.verum`](../../../../hs/t/n/verum_map_view.verum) | `now == 5` in a view, and that `10 - m[who]` does not wrap around, where a later call writes any number | `Checked 10 theorems; No failures!` | both are refused |

The reference guide says of a view that reads a `Map` that "it always shows the current entry".

## Why it matters

[`map-reads.verum`](../../../../examples/verum/foundry-test/map-reads.verum) is a correct program.
It is a safe that the Owner opens with some ether, to which anybody can add, and from which the Owner takes what the Owner has: `check(amount <= has(Owner) and amount <= total)`.
The compiler of the starting point verified it, with 100 theorems.
In [`Safe.t.sol`](Safe.t.sol), the Owner puts in 1 ether, somebody else adds 9, and the Owner then asks for 1 ether ten times.
On a local EVM, with the Solidity that it emitted:

```text
[FAIL: the Owner took the savings of others] test_owner_takes_only_what_the_owner_has()
[FAIL: the view shows an old entry] test_view_shows_the_current_entry()
```

The Owner got all 10 ether.
With the Solidity that is emitted now, both tests pass.

## The cause

- The optimizer (`hs/src/Reach/Optimize.hs`) remembers what a `Map` holds, from each read and write, and replaces a later read of the same entry.
  It forgot that after a branch, and for the loops of `Array.map` and `Array.reduce`, but not for `while` and `reduce`, nor for views.
  It runs before the verifier and before the code generators, for every network and for the JavaScript frontend.
- The verifier (`hs/src/Reach/Verify/SMT.hs`) checked the claims in a view once, where the view is set.

## The rule

**Code that runs later reads a `Map` as it is then, and its claims are proved for that.**

- Before a loop, the optimizer forgets the maps that the loop writes, also in the steps and loops inside it. That is for the invariant, the condition, the body, and what follows the loop.
- In a view, it forgets every map that the view reads.
- The verifier checks the claims in a view where it is set, and again at the end of each step that leaves it set, if a map that it reads may have changed. These are the states in which somebody can call it. Once the program has ended, nobody can.
- The verifier forgets all maps at a loop, as before, but now it knows that one which the loop does not write is what it was. Without that, a true claim in a view about such a map, which 0.1.24 accepted, would be refused.

`Reach.MapUses` finds the maps that a part of a program reads or writes.

## To repeat it

With `verumc` 0.1.24 from the releases, and then with this version:

```bash
verumc --sol --no-smt-cache -o out examples/verum/foundry-test/map-reads.verum
mkdir -p safe/src safe/test
cp out/map-reads.main.sol safe/src/Safe.sol
cp research/verum/evidence/map-later/Safe.t.sol safe/test/
(cd safe && forge test --isolate --via-ir --optimize)

PROGRAMS=map-reads scripts/check-verum-differential.sh
scripts/check-verum-regressions.py map-later
```

The reference interpreter shares only the parser with the compiler.
With the old compiler, it disagreed with the contract after two calls.

## Why nothing noticed

- One did, and was not noticed: [`pr1297.rsh`](../../../../hs/t/n/pr1297.rsh) was a test of a program that verifies, and its invariant is false. It is now a test of one that is refused, and [a corrected one](../../../../hs/t/y/pr1297.rsh) verifies.
- None of 47 example programs has this pattern: the curated `verified-*` examples, those with `verum` in their name, and the playground. The compilers before and after the change emit the same Solidity for 46 of them, except for the numbers in names, and refuse none that they accepted. The other one needs Algorand's `goal`, which was not there for this.
- The random programs of [the false claims](../false-claims/README.md) were all refused as they should be, so they do not have this pattern either.
- A claim cannot show it: the verifier was given the program after the optimizer had changed it.

`map-reads.verum` is now one of the programs that are compared with the interpreter in CI.

## Limits

- The mistake was found by reading the optimizer, and not by a search. It may have others: it is trusted, and nothing proves that it preserves meaning.
- A program can now be refused that was accepted: one with a claim in a view that is true where the view is set, and that cannot be proved of a later state. An invariant such as `Map.all(m, fn (v) => v <= 10)` proves it, as in [`verum_map_later.verum`](../../../../hs/t/y/verum_map_later.verum).
- On Algorand the same optimizer is used, so the same programs are affected. The contract was only run on an EVM.
- No contract was deployed to a network.
