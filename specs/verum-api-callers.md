# Feature: every `api` says who may call it

Status on 2026-12-24: **approved and implemented**, with the recommendations in [Decisions](#decisions).

## Feature Description

An `api` declaration must say who may call its functions, or the program is refused.

```verum
api Owner by Merchant { spend: (UInt) -> UInt }     // one participant
api Customer by anyone { pay: (UInt) -> UInt }      // open, on purpose
api Buyer by rule {                                 // each function states its rule
  deposit: () -> ()
  settle: (Bool) -> ()
}

call Buyer.deposit() allowing true paying price as k1 { let buyer = this ... }
call Buyer.settle(release) allowing this == buyer as k2 { ... }
```

The compiler turns a rule into a `check`, which the contract enforces, and an `assert`, which the verifier must prove.

## User Story

As a contract author
I want the compiler to ask who may call each function
So that forgetting the answer is an error, and not a contract that anyone can empty

## Problem Statement

`Owner` in `api Owner { spend: (UInt) -> UInt }` is only a name.
On `main` at `31b90e9`:

- [`anyone-can-withdraw.verum`](../research/verum/evidence/limits/anyone-can-withdraw.verum) verifies, with 45 theorems.
- In Foundry, a customer pays 10 ether, and a stranger calls `Owner_spend` and receives all of it.

### An open pull request already covers part of this

[#108](https://github.com/KBryan/verified-solidity/pull/108) (draft) adds one clause, `allowing e`, and no `by`.
It does not do what this item asks:

| | #108 | This spec |
|---|---|---|
| `anyone-can-withdraw.verum` as written | compiles, with warning `RW0007` | **refused** |
| A program in which no function has a rule | compiles, with a warning for each `api` | refused |
| Where a reader finds the rule | in each handler | in the declaration, or in each handler for `by rule` |
| New words | `allowing` | `by`, `anyone`, `rule`, `allowing` |
| An "open" function that checks its caller anyway | accepted | refused |

#108 rejected `by` because `by P` and `by anyone` alone have no honest answer for a set of owners, and because `by rule` adds words.
The first point is right, so this spec has a third form.
The second is the price of making the declaration say who may call.

Much of #108 can be reused: the `allowing` clause, the lowering to `check` and `assert`, the test for a participant that has not acted, `CallerRules.t.sol`, and the change to the guard checker.
It conflicts with `main` in `Lower.hs` and the changelog.

## Solution Statement

### Syntax

```
decl    : 'api' ident ('by' ident)? fieldBlock | ...
handler : 'on' 'api' apiFun '(' ... ')' ('allowing' expr)? clauses 'as' ident block ...
stmt    : 'call' apiFun '(' ... ')' ('allowing' expr)? clauses 'as' ident block?
```

- `by` is optional in the grammar, and its absence is refused afterwards.
  That gives a message that explains the choice, instead of a syntax error.
- `by`, `anyone` and `rule` are special only between the name of an `api` and its `{`.
  They stay usable as names: level 10 has a field called `by`.
- `allowing` becomes a clause word, like `checking`, and can no longer be a name.
  No program in this repository uses it as one.

### Meaning

| Declaration | Each handler of the `api` |
|---|---|
| `by P` | has the rule `this == P` |
| `by anyone` | has no rule |
| `by rule` | must have `allowing e`: a condition on `this`, or `true` for an open function |

A rule `e` becomes, on the handler's own line:

- `check(e, "...")` before the author's own checks;
- `assert(e, "...")` as the first item of the block.

The `check` protects the contract.
The `assert` makes the verifier notice if a later change to the lowering loses the `check`.
Nothing is assumed that was not checked.

### Sets of owners, and accounts chosen at run time

A declaration comes before the first step, so it can only name participants.
Accounts that are published, stored or computed do not exist there yet.
These use `by rule`, where the rule is in the handler and can see them:

| Case | Rule |
|---|---|
| A fixed set (level 10) | `allowing isOwner(this)` |
| Named accounts (level 12) | `allowing this == first or this == second` |
| An account chosen at run time (escrow) | `allowing this == buyer` |
| An owner that can change (`reentrancy-token_bank`) | `allowing this == owner` |
| Members in a `Map` (level 11) | `allowing isWaiting(this)` |
| Open and restricted functions in one `api` (level 12) | `allowing true` on the open one |

**`by anyone` must not become the way out.**
An author who gets an error about `by` could write `by anyone` and keep `check(this == buyer)` in the handler.
The declaration would then be false, and the `assert` missing.
So in a handler that is open (`by anyone`, or `allowing true`), a `check` or `enforce` that decides on the caller is refused.

A condition is split at each `and`, `or` and `not`.
A part decides on the caller if it mentions `this` and is not an ordering (`<`, `<=`, `>`, `>=`).

| Part | |
|---|---|
| `this == buyer`, `isOwner(this)`, `not winners.member(this)` | refused in an open handler |
| `value <= held(this)`, `amount <= UInt.max - held(this)` | allowed: a limit on an amount, as in an ERC-20 |

An `assert` on the caller is not refused, because in an open handler the verifier rejects it anyway.

This test reads the text and is not a proof.
It misses a condition that is first given a name (`let ok = this == buyer`), hidden in a function without `this` as an argument, or written as an ordering.
It also refuses some harmless conditions, such as `held(this) == 0`; `by rule` with `allowing held(this) == 0` is then the way to write them.

**An `api` is not a value.**
Found while implementing: `serve(A)`, where `serve` is imported from a `.rsh` file and does `call(A.f)`, compiled and lost the rule.
So the name of an `api` is refused everywhere but in `call A.f(...)` and `on api A.f(...)`.

### Error or warning

| | Error (proposed) | Warning |
|---|---|---|
| `anyone-can-withdraw.verum` | refused | still emits Solidity |
| In CI, and for an agent that reads the exit code | seen | easily missed |
| Existing programs | each needs an edit | keep compiling |
| Cost of an open `api` | two words | a warning that never goes away, or the same two words |
| Principle 1, "proved, checked, or refused" | kept | broken: the omission is neither |

A warning keeps old programs compiling, and that is its only advantage.
Verum has no release that others depend on, the edit is mechanical, and the message gives it.
I recommend the error.

```
`api Owner` does not say who may call it. Write `api Owner by P` if only the participant P may,
or `api Owner by anyone` if everyone may. For a set of accounts, or one chosen while the program
runs, write `by rule` and give each function `allowing <condition on this>`.
```

### What was tried

The proposed lowering, written by hand in today's Verum and compiled at `31b90e9`:

| Program | With the rules | With the generated `check` removed |
|---|---|---|
| `anyone-can-withdraw`, `this == Merchant` | verifies, 48 theorems (45 without) | rejected by the `assert` |
| `escrow-verum`, `this == buyer` | verifies, 14 | rejected by the `assert` |
| Level 10, `isOwner(this)` twice | verifies, 87 | rejected by the `assert` in `propose` |
| Level 11, two rules on the `Map` | verifies, 94 | rejected by the `assert` in `takeRation` |
| Level 12, `accept` and `cancel` | verifies, 97 | rejected by the `assert` in `cancel` |

- In Foundry, with `this == Merchant`, the stranger's call reverts and the merchant's is paid.
- The first program also verifies and compiles to TEAL for Algorand.
- A rule about a participant that has not acted yet gives `RE0085: Value cannot exist at runtime`. This is safe, but unclear.
- Participants called `anyone` and `rule` compile today, so the new meanings need a refusal.

## Relevant Files

- `hs/src/Reach/Verum/Syntax.hs`, `Parser.hs`, `Lexer.hs`: the declaration, the clause and the word `allowing`.
- `hs/src/Reach/Verum/Lower.hs`: the rules and refusals.
- `hs/grammar/Verum.g4`; `scripts/check-verum-grammar.py`; the generated editor parser in `vsce/server/src/verum/gen/`.
- `vsce/server/src/verum/`: completion, hover, formatting, hints, outline, rename and their checks; `vsce/syntaxes/verum.tmLanguage.json`.
- `scripts/check-verum-guards.py`: `by P` and `allowing e` are guards, so removing each must be noticed.
- `examples/verum/foundry-test/`: `guards.json`, `test/Authority.t.sol`.
- `hs/test/Reach/Test_Verum.hs`: line 315 has an `api` in a string.
- Docs: `verum`, `verum-reference`, `verum-guarantees`, `verum-agents`, `verum-frontend` and `verified-solidity-start` guides; `docs/src/rsh/errors/index.md`; the changelog.
- `research/verum/`: `capability-matrix.md`, `compiler-correctness.md`, `proposals/README.md`, finding F10 in `evaluation/README.md`.

### New Files

- `hs/t/y/verum_api_by.verum`, `verum_api_rule.verum`, `verum_api_words.verum`.
- `hs/t/n/verum_api_*.verum`: one for each refusal below.
- `examples/verum/foundry-test/caller-rules.verum` and `test/CallerRules.t.sol` (from #108).
- `research/verum/evidence/limits/anyone-can-withdraw-declared.verum`: the same mistake with `by anyone`.

### Programs that must migrate

Of the tracked `.verum` files, 66 have 82 `api` declarations.
62 files are migrated, 3 are recorded evidence, and 1 becomes the example of the refusal.

**`examples/`, 24 files**

| Programs | Change |
|---|---|
| `fee-splitter-verum`; levels 01, 02, 03, 04, 07 and 09, each with its rejected variant (13 files) | `by anyone` |
| `escrow-verum`, `escrow-verum-algo` | `Buyer by rule`: `deposit` allows `true`, `settle` allows `this == buyer` |
| Level 10 and `rejected-one-owner` | `Anyone by anyone`; `Owner by rule`, with `isOwner(this)` twice |
| Level 11 | `Villager by rule`: `join` allows `isNone(waiting[this])`, `donate` allows `true`, `takeRation` allows `isWaiting(this)` |
| Level 11 `rejected-no-members` | `by anyone`: nothing in it looks at the caller |
| Level 12 and `rejected-early-execute` | `Worker by rule`; `Agent by rule`: `execute` allows `true`, `cancel` allows `this == Proposer` |
| `merchant-treasury`: `index`, `corrected`, `rejected-overspend` | `Customer by anyone`; `Owner by Merchant` |

**`hs/t/`, 8 files**: `by anyone` in `y/verum_{fork,protocol,reduce,reduce_timeout,reference}` and `n/verum_{call_within,fork_case_claim,twice_api}`.
The negative ones need it so that they still fail for their own reason.

**`research/verum/evidence/limits/`, 4 files**

- `anyone-can-withdraw`: unchanged, and now refused.
- `anyone-can-withdraw-asserted`, `never-pays-out`, `payment-bound`: `by anyone`, so that each still shows its own limit.

**`research/verum/evidence/smartbugs/ports/`, 27 files**

| Ports | Change |
|---|---|
| `access_control-constructor_name` and `access_control-multiowned` (`mistake` and `corrected`), `front_running-reward/mistake`, `unchecked_low_level_calls-homey_jar/port` | `by rule` |
| `reentrancy-token_bank/port` | `Holder by anyone`, `Admin by rule` |
| `other-open_address_lottery/port` | `Player by rule`, `Admin by Owner` |
| `other-crypto_roulette/port` | `Player by anyone`, `Admin by Owner` |
| `other-open_address_lottery/refused`, `unchecked_low_level_calls-homey_jar/refused` | `Admin by Owner` |
| The other 16 | `by anyone` |

In the two `access_control` mistakes, the unprotected function must now say `allowing true`.
The mistake can still be made, but no longer by leaving something out.

**Not migrated:** three programs in `research/verum/evidence/merchant-treasury/{generate,repair}` and the answers in `agent-repair/`.
They record what an agent wrote, no check compiles them, and their READMEs will say that they predate `by`.

Where a handler already has the `check`, and perhaps the `assert`, the rule replaces them.

## Contract

**Risk**: R3.
A mistake lets the wrong account withdraw, or records a rule that is not enforced.
The repository rates `hs/src/Reach/Verum/` and `hs/grammar/` High.
Someone who did not write it must review `Lower.hs`, `Parser.hs` and `Lexer.hs`.

**Invariants**:

1. Each handler of an `api by P`, and each `allowing e` other than `true`, is lowered to both the `check` and the `assert`, or the program is refused.
2. This holds for `call`, `reduce` and `fork`, with and without `checking`, and for the numbered `_reachp_N` entry points as well as the named ones.
3. The `check` comes before any effect of the handler.
4. An `api` that says `by anyone` lowers to exactly the text it lowers to today.
5. The lowering adds no `assume` and no new solver fact; `hs/src/Reach/Verify/` and `hs/smt2/` do not change.
6. Each construct stays on its source line.
7. The ABI of every migrated program is unchanged.

**Refusals**, each `RP0014`, before evaluation and before any file is written:

| Program | Reason given |
|---|---|
| `api` without `by` | the message above |
| `by X`, where `X` is not a participant of this protocol | only a participant is known here; use `by rule` for other accounts |
| `by P`, or a rule that names `P`, in a handler before `P` has acted | the address of `P` is not known yet |
| A `by rule` handler without `allowing` | say who may call it |
| `allowing` in an `api` declared `by P` or `by anyone` | the declaration already says it |
| `allowing` on `publishes`, `pays` or `on P` | only that participant can act there |
| `allowing e`, where `e` neither mentions `this` nor is `true` | it says nothing about the caller; use `checking` |
| A `check` or `enforce` that decides on the caller in an open handler | not open; use `by rule` |
| `by anyone` or `by rule` when a participant has that name | ambiguous; rename the participant |

**Failure behaviour**:

- Lowering is a pure function, so a refusal leaves no partial output.
- If a rule cannot be proved, or the solver answers `unknown`, the program is rejected and no Solidity is emitted.
- A rule is evaluated twice, before and after the call's payment. One that depends on `balance()` can therefore be rejected although its `check` passes. This is safe, and the message of the `assert` says it.
- `RE0085` still catches a use of an unknown address that the lowering's own test misses.

**ETH and ALGO**: both.
The change is in the frontend, before the connectors.

**Simpler alternatives rejected**:

- *No new syntax; warn when nothing constrains `this`.* A heuristic that misses cases, fires on every open `api`, and does not refuse the example.
- *`allowing` only, as in #108.* One word instead of four, and one way to write a rule. But the declaration does not say who may call, and programs without any rule still compile. If you prefer its syntax, making its warning an error would also meet the goal.
- *`by P` and `by anyone` only.* There is no honest form for levels 10, 11, 12 or the escrow, so authors would write `by anyone`.
- *`by a, b, c` or `by buyer`, with addresses.* These values do not exist where the `api` is declared, and a list does not cover members of a `Map`.
- *Only the `check`, without the `assert`.* A lowering bug that lost it would go unnoticed.
- *Accept missing `by` under `verum 0.1` and require it in `verum 0.2`.* Two dialects, and the unsafe one would stay the default.

## Implementation Plan

### Phase 1: Foundation
Failing tests, the syntax tree, the grammar and both parsers.

### Phase 2: Core Implementation
The rules, then the refusals.

### Phase 3: Integration
Migration, editor support, the guard checker and the docs.

## Step by Step Tasks

### 1. Write the failing tests
- Add the goldens and `CallerRules.t.sol`, and record how each fails on `main`.
- Save the Solidity and ABI of every program that will migrate, for comparison.

### 2. Parse `by` and `allowing`
- Extend `Syntax.hs`, `Parser.hs`, `Lexer.hs` and `Verum.g4`, and regenerate the editor parser with its script.

### 3. Lower the rules
- Add the `check` and the `assert` for `call`, `reduce` and `fork`. Start from #108.

### 4. Add the refusals
- One at a time, each with its golden.

### 5. Migrate the programs
- Follow the list above. Compare the ABI and Solidity with those saved in step 1, and explain each difference.

### 6. Update the tools
- Completion, hover, highlighting, formatting, outline and rename; the guard checker and `guards.json`.

### 7. Update the docs
- The files listed above. The guarantees page must say that `by anyone` and a wrong rule still verify.

### 8. Run the validation commands

## Testing Strategy

### Unit Tests
Specs in `Test_Verum.hs`: each rule gives one `check` and one `assert` on the handler's line, and `by anyone` gives the same text as before.

### Integration Tests
Foundry: for `by P` and `by rule`, in `call`, `reduce` and `fork`, with and without `checking`, a stranger reverts and the right account succeeds, through both the named and the numbered entry points.
Algorand: `examples/escrow-verum-algo/devnet-test` refuses a stranger.

### Negative Cases
- One golden for each row of the table of refusals.
- With the generated `check` removed from the lowering in a scratch build, every program with a rule is rejected by its `assert`. This is run once and reported; no switch for it is added.
- `check-verum-guards.py` replaces each rule by an open one, and the verifier or a test must notice.

### Edge Cases
- `call` without `checking`, and without a block.
- `by`, `anyone` and `rule` as ordinary names.
- `by` or `{` on the next line: `{` may be there today.
- An `api` with no handler still needs `by`.
- A participant that gets its address from `P.set(a)`.

## Acceptance Criteria

1. `anyone-can-withdraw.verum` is refused, and the message names `by P` and `by anyone`.
2. With `by Merchant` it verifies, a stranger's `Owner_spend` reverts in Foundry, and the merchant's succeeds.
3. Every row of the table of refusals has a golden, and none emits Solidity.
4. Every program with a rule is rejected when the generated `check` is removed.
5. All 62 migrated programs keep their ABI and their result: the same verdict, and the same category for rejected ones. A program with only `by anyone` emits the same Solidity as before, apart from source positions.
6. The existing playground, authority, differential and SmartBugs tests pass, changed only where a function's caller rule moved.
7. The grammar, both parsers and the editor agree on every program.
8. The guarantees page and capability matrix say what is now refused, and what still verifies.

## Validation Commands

```bash
cd hs && make expand && make hs-build
scripts/check-goldens.py
scripts/check-verum-playground.sh
python3 scripts/check-verum-guards.py
scripts/check-verum-grammar.sh
scripts/check-verum-editor-parser.sh
scripts/check-verified-examples.sh
python3 scripts/check-verum-smartbugs.py
examples/escrow-verum-algo/devnet-test/run.sh
cd hs && make hs-format
make sh-lint      # if a script changed
```

## Work Breakdown

**Complexity**: M — 8 steps, about 15 new files (mostly small goldens), one High-risk subsystem plus the editor and docs, no migration of deployed contracts and no external integration.
**Recommended tickets**: 1.
The rubric suggests 3 to 5, but the error and the migration cannot ship apart, and the task asks for one pull request for each item.

| # | Title | Type | Scope | Domain | Priority | Depends On | AC |
|---|---|---|---|---|---|---|---|
| 1 | Require every Verum `api` to say who may call it | feature | Steps 1 to 8: the syntax, rules, refusals, migration, tools and docs | solidity | 1 | — | 1 to 8 |

## What this does not cover

- A wrong rule. `by anyone` on a function that pays out, and `allowing this == this`, both verify.
- Who is paid. An allowed caller can still name any recipient the program accepts.
- Participants' own steps, which Reach already restricts.
- `.rsh` programs, where an `API` has no such declaration.

## Decisions

Approved as recommended. Closing #108 is left to its author.

1. **`by` as here, or #108's `allowing` alone with its warning made an error?** I recommend `by`: your task asks for it, and it puts the answer where the function is declared.
2. **If `by`, may #108 be closed once this replaces it?** I have not changed or commented on it.
3. **Is `by rule` the right third form?** It is not in proposal 2. Without it there is no honest way to write levels 10, 11, 12 or the escrow.
4. **An error at once, with no warning period?** I recommend yes.
5. **Refuse a caller check in an open handler?** I recommend yes, knowing that it is a test of the text and can be avoided.
