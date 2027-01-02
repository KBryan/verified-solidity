# What "verified" rests on

Status on 2026-12-24.
Each statement says how it is known: **proved** (by Z3, for each program), **enforced** (the compiler refuses otherwise), **checked at run time**, **tested**, or **reasoned** (from reading the code).
No model checker is used, and no part of the compiler is itself proved correct.

A small core of Verum has [a formal semantics](formal/README.md) in Lean, with a proof that a research compiler preserves it; that is not a proof about this compiler.
[What connects the two](formal/production-correspondence.md) is tested: the model reads functions from the production parser, and the same cases are run on the model, the interpreter and the contract, and compared with what Z3 proves.

## Guarantees by layer

| Property | Verum | Reach | Backend | Evidence |
|---|---|---|---|---|
| Arithmetic safety | Always on; a program cannot turn it off (enforced) | One theorem for each operation that could go wrong (proved); operations that ranges show to be safe, or on numbers with a result that is a `UInt`, are skipped | Proved operations are emitted `unchecked` in Solidity. TEAL's own arithmetic also stops on overflow | level 02, `sol_only` golden tests |
| Asset conservation | Same as Reach | Transfers are covered by the balance, and it is zero at the end (proved) | The balance is tracked in the contract's state; tokens are measured before and after a call to another contract, and not when they are paid in, so a token that takes a fee is not noticed | levels 06, 08, 09; fuzzed treasury |
| Authorization | Only what the author writes | `check` is a run-time check that proofs can use; `assert` is proved | `require` on `msg.sender` | level 10; [`limits`](evidence/limits) |
| Information flow | `reveal` marks what leaves a participant | `unknowable` is decided on a graph of who knows what (proved, for an ideal hash) | A commitment is a hash of the value and a salt | levels 05 and 06 |
| Termination | No recursion (enforced) | Every iteration of a loop needs a publication (enforced), so each step is finite | Gas or opcode budget | the compiler rejects a `loop` without one |
| Settlement | Same as Reach | Nothing is left when the program ends (proved). A program that never ends has no such claim | A transfer that is refused reverts the step | levels 08 and 09; `never-pays-out.verum` |
| Semantic preservation | Lowered to Reach text, with the same lines | Several transformations before the backends | Solidity and TEAL generators | tested only |

The verifier works on Reach's intermediate program, before it is turned into Solidity or TEAL.
Everything after that point is trusted.

## Nine questions

### 1. Does lowering preserve semantics?

Tested, not proved.
Verum has no formal semantics of its own: its meaning is the Reach program it lowers to.
Specs check that operations are parenthesized, lines are kept, and neither `assume` nor a refined function type is ever emitted.
Constructs whose meaning would differ are refused, and golden tests cover each refusal.
The behavioural tests run the 14 programs of the playground.
They are also compared with contracts written by hand from their [requirements](evaluation/requirements.md), on random sequences of calls; no difference was found that was not a mistake in the hand-written one.
A lowering bug would verify a different contract from the one written, so `hs/src/Reach/Verum/` is a high-risk area.

Since 2026-12-25 a [reference interpreter](assurance/reference-interpreter.md) runs Verum programs from their syntax tree, and `scripts/check-verum-differential.sh` makes the same random calls on it and on the contract.
All 16 programs of the playground agree, also in CI.
It was written because a lowering in which `delete` did nothing passed every check there was; it finds that one, and [ten more that were planted](assurance/differential-testing.md#can-it-find-anything).
It shares the parser with the compiler, and [refuses by name](assurance/reference-interpreter.md#what-it-does-not-support) what it does not support.

### 2. Are refinement obligations consistent?

Yes, as far as tested.
Verum lowers a refinement to a value check, which Reach turns into an `assert`.
Reach assumes refinements in interfaces and function types for honest participants, so Verum refuses those positions.
Reach ignores refinements in the types of arrays and maps, so since 2026-12-24 Verum refuses those as well.

### 3. Are arithmetic obligations the same for each backend?

Yes, by one generic proof.
The verifier leaves `UInt.max` as an unknown number of at least 2^64 - 1.
What it proves therefore holds for Algorand's 64 bits and Ethereum's 256 (reasoned), as long as each operation is encoded for every value of `UInt.max`.
Until 2027-01-01 one was not: `UInt(w, true)` was the identity, with the range of a `UInt` assumed of its result, so it proved that `w` fits.
On Algorand it keeps the low 64 bits, so `UInt256(UInt(w, true)) == w` verified and was false there; Ethereum was not affected, since its `UInt` is as wide as `UInt256`.
Now it is `w` modulo `UInt.max + 1`.
Counterexamples often show 2^64 - 1, the smallest value it may have.
`verifyPerConnector`, which would replace this proof, cannot be set from Verum.

### 4. Can an option weaken a mandatory guarantee?

One could, and it is fixed.

| Attempt | Result |
|---|---|
| `setOptions({ verifyArithmetic: false })` | refused, `RP0014` |
| `assume`, `unstrict` | refused, `RP0014` |
| The environment variable that disables verification, with `--sol` | already refused |
| The same variable with plain `reachc` | **emitted unverified Solidity and exited with 0**; now refused, with a test |
| `--stop-after-eval` | exits with 0 before verification, but emits nothing |
| `--verify-timeout` with a small limit | more claims are undecided, so more programs are rejected |
| `UInt(z, true)` | truncates; this is explicit in the program. The verifier takes the result to be `z` modulo `UInt.max + 1`, and, until 2027-01-01, took it to be `z` |
| An imported `.rsh` module | Reach's rules apply inside it; a documented escape hatch |

### 5. Do diagnostics keep their place in the source?

Lines, yes; columns, only for syntax errors and refusals.
The JSON gives `null` for a column it does not know.
An error raised inside the standard library is reported at the line that calls it.

### 6. Can code that the compiler adds change behaviour?

It adds `init`, `commit` and `exit`, from the structure of the protocol.
A `commit` ends a consensus step, which decides what goes into one transaction, so the placement is visible to callers.
It is fixed by the syntax: a `publishes` block is one step.
The compiler also adds checks that steps happen in order, that the paid amount is right, and that deadlines are met.
The specs and golden tests pin where these go.

### 7. Are solver failures handled conservatively?

Yes.
`unknown` and timeouts count against the program, which is then rejected.
Specs check this with a solver that answers `unknown` to everything.
If Z3 is missing, the outcome is `environment_error` and nothing is emitted.

One caveat: answers are cached in `.reach/smt-cache`, and a cached `unsat` is trusted.
Someone who can write to that directory can make a false claim pass.
An undecided answer is cached as well, so compiling again with the same `--verify-timeout` gives it again; that can only reject a program.
Do not share the cache, or restore it from an untrusted build, for a contract that matters.
`--no-smt-cache` verifies without reading or writing it, and `verify.json` records the solver's version, whether the cache was on, and how many queries it answered.
A test plants a false `unsat`: the default run accepts the program and reports hits, and `--no-smt-cache` rejects it.

### 8. Are private and public values kept apart?

Yes, where they are used.
A participant's private value cannot be used in a step without being published, and `reveal` is the only way to declassify it (enforced).
That a published value does not give a secret away is proved only when the program says `unknowable`.
It follows both what a published value gives away and what can be computed from it. Until 2026-12-23 it missed cases of both ([evidence](evidence/smartbugs/README.md#a-gap-in-unknowable)).
Without that line, `rejected-early-reveal.verum` would compile.

### 9. What is outside the verifier?

- Whether a step can happen, and whether money can be withdrawn.
- Whether the program names the right account in an `api`'s `by` or `allowing`. That it names one, and that nobody else can call, is enforced and proved.
- Transaction order, delays and fees.
- Hash collisions and weak salts.
- What other contracts and tokens do.
- Most facts about a whole `Map`.
- Ether that is forced into the contract, and whether a payment could make the balance exceed `UInt.max`, which is assumed not to happen.
- The compiler after verification, Z3, `solc`, the EVM and the AVM.

### 9. Has the verifier been wrong?

Yes. The first three times that we know of:

- Until 2026-12-19 it reused a fact about a `Map` after a loop variable in it had changed (commit `8404118`).
- Until 2026-12-25 it took a calculation in a branch to be in range on every path, so `if x >= y { x - y } else { 0 }` proved `x >= y`.
  The encoding forgot the path, and the optimizer moved the calculation out of the branch before the verifier saw it.
  Either one was enough.
- Until 2026-12-25 it took every `Map.reduce` not to depend on the order of the entries.
  The reference asks for that, but nothing checked it.

More were corrected since: products of `muldiv` that do not fit, checks in an invariant that nothing proved, time that was taken to pass one block at a time, arithmetic on two numbers of the program, for which no claim was made, `unknowable` claims about a value that is computed twice, a truncating cast that was taken to keep its value, which proved false claims for Algorand, the end of a `BytesDyn.slice`, which was taken not to overflow, and an old value of a `Map` that a loop or a view used, [in the contract as well](evidence/map-later/README.md).
Each has its programs in the [regression matrix](assurance/regression-matrix.md).
Two of these were found by random programs: the arithmetic by random functions, on the first run, and `unknowable` by random protocols.
[25 seeds](evidence/correspondence/README.md) of random functions have found no other, and neither have [1000 random protocols](evidence/false-claims/README.md).

The first three were found by hand, by trying to prove something false.
The [spec](../../specs/verifier-branch-soundness.md) has the programs, among them a "verified" bank that lost another account's savings on a simulated EVM.
No test in the repository noticed, because a test that expects a proof cannot tell a true claim from a false one.

## Trusted base

A verified contract is as trustworthy as all of these:
the Verum lexer, parser and lowering; Reach's evaluator, linearizer and optimizer; the encoding for Z3; Z3 and its cache; the Solidity and TEAL generators; and `solc`.

## How to reduce it

In order of value for effort:

1. Test Verum programs against a reference interpreter with random inputs, to find differences between the verified program and the emitted contract.
   Done on 2026-12-25 for the 16 programs of the playground: [differential testing](assurance/differential-testing.md). Programs that nobody wrote for a test would find more.
2. Run Verum contracts on an Algorand devnet, as is done for Solidity on a simulated EVM.
   Begun on 2026-12-29 with four small programs, each for a mistake that was found: see the [capability matrix](capability-matrix.md#tools). The playground is not run there.
3. Record the solver's version and cache use in the verification report, and add an option to verify without the cache.
   Done on 2026-12-24: `vr_solver`, `vr_cache` and `--no-smt-cache`.
4. Write down the meaning of a small core of Verum, and prove that lowering respects it.
