# Feature: Verum, a simple, functional, verified language for blockchain contracts

> **Verum** and the `.verum` extension are working names.
> Renaming means changing one module name, one file extension and the docs.

## Feature Description
Verum is a new contract language built on this repository's verified core.
It aims to be simpler, more expressive, functional and safe by default compared with the current surface languages, `.rsh` (JavaScript syntax) and `.rmo` (Python syntax).
A Verum program is lowered to Reach and then goes through the existing evaluator, the Z3 verifier and the Solidity/TEAL connectors.
The language therefore inherits every proof Reach makes: token linearity, sufficient balances, honest assertions under both participant models, and arithmetic safety.
It also adds guarantees that come from its syntax:

- **Simple.**
  It has a small set of keywords.
  Protocol structure is part of the syntax: `participant`, `at Alice { ... }`, `Alice publishes x paying w { ... }`, `within d else ...`.
  The compiler inserts `init()`, `commit()` and `exit()` where the structure requires them, so users cannot forget them or put them in the wrong place.
  It has no `.only(() => ...)` callbacks, no method-chain step syntax and no `var`.
- **Functional.**
  Everything is an expression, and every value is immutable.
  It has algebraic data types (`type Shape = Circle { r: UInt } | Square { s: UInt }`) and exhaustive `match`, both lowering onto Reach's native `Data` and `.match`.
  It has records, lambdas, and pipelines (`xs |> Array.map(f)`).
  Loops are folds: `loop (state = init) invariant P while C { ... next newState }`.
- **Safe.**
  - Arithmetic verification (`verifyArithmetic`) is always on and cannot be switched off, so overflow, underflow and division by zero are proved impossible on every compile.
  - Type annotations on function parameters and results are checked.
  - Refinement types (`{ x: UInt | x > 0 }`) become proof obligations, checked at every call site.
  - User code can never lower to an `assume`.
  - Shadowing, direct recursion and explicit `commit`/`exit` are refused at compile time.

The grammar is written once, in ANTLR 4 (`hs/grammar/Verum.g4`).
That file is the language's normative definition, and CI checks it against the Haskell parser over the whole test corpus.
Editor tooling, such as the existing `vsce/` extension, can later generate a TypeScript parser from the same file.

A taste of the language, ported from `examples/rps-7-loops` (whose `.rsh` original is about 120 lines):

```
verum 0.1
// Rock-paper-scissors with rematches on a draw.

let (isHand, ROCK, PAPER, SCISSORS) = makeEnum(3)
let (isOutcome, B_WINS, DRAW, A_WINS) = makeEnum(3)

fn winner(a: UInt, b: UInt) -> UInt = (a + (4 - b)) % 3

assert(winner(ROCK, PAPER) == B_WINS)
forall(UInt, fn(a) => forall(UInt, fn(b) => assert(isOutcome(winner(a, b)))))

interface Player {
  ..hasRandom
  getHand: () -> UInt
  seeOutcome: (UInt) -> ()
  informTimeout: () -> ()
}

protocol main {
  participant Alice { ..Player, wager: UInt, deadline: UInt }
  participant Bob { ..Player, acceptWager: (UInt) -> () }

  fn informTimeout() { each [Alice, Bob] { interact.informTimeout() } }

  at Alice {
    let wager = reveal(interact.wager)
    let deadline = reveal(interact.deadline)
  }
  Alice publishes (wager, deadline) paying wager

  at Bob { interact.acceptWager(wager) }
  Bob pays wager within deadline else closeTo(Alice, informTimeout) {
    let outcome = loop (outcome = DRAW)
      invariant balance() == 2 * wager and isOutcome(outcome)
      while outcome == DRAW {
        at Alice {
          let _hand = interact.getHand()
          let (_commit, _salt) = makeCommitment(interact, _hand)
          let commitAlice = reveal(_commit)
        }
        Alice publishes commitAlice within deadline else closeTo(Bob, informTimeout)
        unknowable(Bob, Alice(_hand, _salt))
        at Bob { let handBob = reveal(interact.getHand()) }
        Bob publishes handBob within deadline else closeTo(Alice, informTimeout)
        at Alice { let salt = reveal(_salt); let handAlice = reveal(_hand) }
        Alice publishes (salt, handAlice) within deadline else closeTo(Bob, informTimeout) {
          checkCommitment(commitAlice, salt, handAlice)
          next winner(handAlice, handBob)
        }
      }
    assert(outcome == A_WINS or outcome == B_WINS)
    transfer 2 * wager to (if outcome == A_WINS { Alice } else { Bob })
  }
  each [Alice, Bob] { interact.seeOutcome(outcome) }
}
```

## User Story
As a smart-contract developer
I want a small, functional language whose structure prevents protocol mistakes and whose compiler proves my contract safe
So that I can write correct, verified contracts with less code and without learning the details of JavaScript-flavoured Reach

## Problem Statement
- **Reach's semantics are strong, but its surface is hard to use.**
  `.rsh` is JavaScript syntax carrying protocol rules that the syntax cannot express:
  - `commit()` and `exit()` must be placed correctly by hand.
  - `init()` must follow the declarations.
  - Step and consensus modes are invisible in the text.
  - Local steps are callbacks (`Alice.only(() => { ... })`).
  - Loops need `var` and reassignment.
  Mistakes surface as evaluator errors rather than being impossible to write.
- **Reach's safest settings are opt-in.**
  `verifyArithmetic` is off by default outside `reach sol`.
  Type annotations do not exist in `.rsh` source except through `is(...)`.
  Reach's refinement types (`Refine`) quietly become an `assume` (unproved) when they appear in a positive position, such as a function's result type.
  That is a trap: the verifier treats the claim as true without proving it.
- **`.rmo` changed the syntax but not the model.**
  It is still statement-oriented, mutable (`var`), and full of callbacks.
- **No machine-readable grammar exists for any Reach surface syntax**, so tools have to reverse-engineer Parsec code.

## Solution Statement
- **A new frontend, `hs/src/Reach/Verum/` (Lexer, Syntax, Parser, Lower) behind a facade module `hs/src/Reach/Verum.hs`.**
  - It parses `.verum` into an explicit AST and lowers it to `.rsh` text, keeping line numbers.
  - It hooks into `Reach.Parser.gatherDeps_file` exactly as `.rmo` does (commit `f585d17`).
  - Nothing after the parser changes, so the verifier and connectors (all High-risk areas) are untouched.
  - Syntax and refusal errors are a new code, `RP0014` (`Err_Parse_Verum`).
- **Lowering targets are pinned before any parser is written.**
  Step 1 adds `.rsh` golden tests that exercise exactly the Reach shapes the lowering will emit:
  - value-level `is` with `Refine` (an assert);
  - `.match` inside an immediately invoked arrow function;
  - several `only` blocks per participant;
  - automatically inserted `init`, `commit` and `exit`;
  - `setOptions({ verifyArithmetic: true })`.
  If Reach's behaviour changes later, those goldens fail before Verum silently changes meaning.
- **The safety rules are written as lowering rules (see Contract).**
  - Every protocol begins with `setOptions({ verifyArithmetic: true })`.
  - Annotations lower only to value-level `is(...)`, which Reach documents as a negative position, where `Refine` means `assert`.
  - The lowering never emits `assume`, and never emits `Refine` inside a `Fun` type.
- **`hs/grammar/Verum.g4` is the normative grammar.**
  `scripts/check-verum-grammar.sh`, running in CI, requires it to accept every accepted corpus file and reject every syntax-negative file.
  ANTLR has no Haskell target (its official targets are Java, C#, Python3, JavaScript, TypeScript, Go, C++, Swift, PHP and Dart), so the production parser is Parsec and the `.g4` file is enforced against it.
  The grammar is brace-delimited and newline-separated, with no significant indentation, because layout-sensitive grammars need target-specific lexer code in ANTLR.
  That keeps `Verum.g4` portable to every ANTLR target.

## Relevant Files
Use these files to implement the feature:

- `hs/src/Reach/Rmo.hs`: the pattern to follow: grammar in the module header, `isRmoPath`, `lowerRmo :: FilePath -> String -> Either RmoError String`, a printer that keeps line numbers (`Out`/`txt`/`goto`), a `reserved` list, and refusals with explanations.
  Do not modify it.
- `hs/src/Reach/Parser.hs`: `ParserError` (add `Err_Parse_Verum`, code 14) and `gatherDeps_file`.
  Add the `.verum` branch next to the `.rmo` one, with the same `expect_thrown` `TokenPn` position.
- `hs/test/Reach/Test_Compiler.hs` (`goldenTests` extension list) and `hs/test/Reach/Test_Eval.hs` (`mkSpecExamplesCoverStrs` extension list): add `".verum"`.
- `hs/package.open.yaml`: the library uses `source-dirs`, so new modules should be picked up automatically.
  If you edit this file, run `make expand`.
  Never edit `hs/package.yaml`.
- `docs/src/rsh/compute/index.md`: the Reach semantics the lowering depends on:
  - `Data` and `.match`: exhaustive and non-redundant, the variable must be bound, and a `default` handler takes an argument.
  - `Refine`: negative position means `assert`, positive position means `assume`.
  - `is`: applications are negative positions.
  - Object spread.
  - Recursion depth limit (`Err_RecursionDepthLimit`).
- `docs/src/rsh/consensus/index.md` (`while`, `invariant`, `continue`, `parallelReduce` with `.case`/`.api_`/`.timeout`, `transfer`, `require`) and `docs/src/rsh/step/index.md` (`only`/`each`, `publish`/`pay`/`timeout`, `closeTo`, `unknowable`, `exit`): protocol lowering targets.
- `docs/src/rsh/appinit/index.md`: `init`, `setOptions`, Participant and API definitions.
- `examples/rps-7-loops/index.rsh`, `examples/rsvp/index.rsh`, `examples/parallelReduce-api-counter/index.rsh`: originals to port.
  Each port must produce an identical ABI.
- `examples/verified-solidity/build/index.main.verify.json`: report format (`vr_verified`, `vr_theoremCount`, `vr_verifyArithmetic`).
- `hs/src/Reach/Compiler.hs`: read only.
  Artifact roots are `takeBaseName ccSource`, so `index.verum` produces `index.main.*`.
- `scripts/reach-sol`: its artifact listing strips only `.rsh` (`basename "$SRC" .rsh`); generalise it to any extension.
- `.github/workflows/ci.yml`: `TASTY_PATTERN`s; add `/verum/`.
  CI has no `goal`, so every Verum golden that CI runs must restrict its protocol to `connectors: [ETH]`, or run on the `reachc --sol` path.
  Note a gap that exists today: no `rmo` pattern runs in CI.
- `docs/src/rsh/errors/index.md`, `docs/src/guide/verified-solidity-start/index.md`, `docs/src/changelog/index.md`, `AGENTS.md`, `manifest.yml`: docs and agent configuration.

### New Files
- `hs/src/Reach/Verum.hs`: facade exporting `VerumError (..)`, `isVerumPath`, `lowerVerum`.
- `hs/src/Reach/Verum/Lexer.hs`: tokens with line and column; comments, newline handling, literal rules.
- `hs/src/Reach/Verum/Syntax.hs`: the AST (`Module`, `Decl`, `Type`, `Expr`, `Pattern`, `Protocol`, `Step`), each node carrying its source line.
- `hs/src/Reach/Verum/Parser.hs`: a Parsec parser over tokens, plus the structural refusals.
- `hs/src/Reach/Verum/Lower.hs`: mode tracking (step, consensus, local), insertion of the structural calls, a printer that keeps line numbers and puts every operation in full parentheses, and the semantic refusals.
- `hs/grammar/Verum.g4`: the normative ANTLR 4 grammar.
- `hs/grammar/verum-syntax-negatives.txt`: the `hs/t/n` files that the grammar must reject.
- `scripts/check-verum-grammar.sh`: the ANTLR conformance check, with pinned versions.
- `hs/t/y/verum_targets_*.rsh`: golden tests that pin each Reach lowering target (step 1).
- `hs/t/y/verum_core.verum`, `verum_adt.verum`, `verum_refine.verum`, `verum_protocol.verum`, `verum_loop.verum`, `verum_reduce.verum`, `verum_lib.verum`, `verum_from_rsh.rsh`: positive goldens.
- `hs/t/n/Err_Parse_Verum.verum` and one `hs/t/n/verum_*.verum` file per refusal (listed under Negative Cases), each with a `.txt` from `make hs-test-accept`.
- `examples/rps-verum/`, `examples/rsvp-verum/`, `examples/api-counter-verum/`: faithful ports, each with `index.verum` and `index.txt`.
- `examples/escrow-verum/`: a new example that shows ADTs, refinement types, `match`, records and pipelines.
- `docs/src/guide/verum/index.md`: the language guide.

## Contract
**Risk**: R3.
A lowering bug produces a deployed financial contract whose proof covers a different program from the one the author wrote.
So does a safety rule that is meant to hold but does not, for example an annotation that becomes an `assume`, or arithmetic checks that end up switched off.
Either breaks the project's central promise and puts funds at risk.
The repository's own floor is lower: `hs/src/Reach/Parser.hs` and the new `Reach/Verum*` modules are unlisted, `scripts/reach-sol` is Medium, and `examples/`, `hs/t/` and `docs/` are Low.
The tier is raised because of what is at stake.
No High-rated path (`Connector/`, `Verify/`, `smt2/`, `sol/`, `stdlib.rsh`, `js/stdlib/`) is modified, and that must stay true.
A reviewer who did not write it must review `Lower.hs` before merge.

**Invariants**:
1. *Meaning is preserved or the program is refused.*
   For every `.verum` input, the result is one of two things.
   Either it is `RP0014`, or it is `.rsh` text whose Reach meaning equals the Verum meaning defined in the language guide: operator precedence and associativity, evaluation order, binding scope, which branch or variant runs, and the order of protocol steps.
   No third result exists.
2. *Line numbers are preserved.*
   Every Verum construct that starts on line N is printed on line N.
   Inserted `init()`, `commit()` and `exit()` calls are printed on the line of the syntax that implies them: the last declaration, a closing `}`, the protocol's closing `}`.
   The output has exactly `max 1 (lines src)` lines.
   An error or counterexample therefore names the `.verum` line the user wrote.
3. *Arithmetic is always verified.*
   Every lowered protocol contains `setOptions({ verifyArithmetic: true })`, and no Verum construct can set it to false.
   Every `verify.json` from a Verum program has `vr_verifyArithmetic: true`.
4. *No user code becomes an `assume`.*
   The lowering never emits the identifier `assume`.
   It never emits `Refine` as, or inside, a `Fun` type's domain or range.
   Refinements are checked only through value-level `is(v, T)`, which Reach documents as a negative position (an assert).
   That is the only way they reach the verifier.
5. *Annotations are checked, never decorative.*
   A parameter annotation `x: T` lowers to `is(x$arg, T)` at function entry.
   A result annotation `-> R` lowers to `return is(result, R)`.
   A wrong base type is a compile error, and a refinement becomes a proof obligation that is checked at every call site and on every return path.
6. *Values are immutable.*
   No lowered program contains reassignment of a user binding.
   The only `var` and assignment emitted are the loop-state threading of `loop`/`next` and `reduce`.
   Those are generated from the fold syntax and are not writable by users.
7. *Protocol structure is total.*
   - Every `publishes`/`pays` with a block ends that block with exactly one inserted `commit()`, unless the block ends in `next`.
   - A protocol that ends in step mode gets exactly one inserted `exit()`.
   - `init()` is inserted exactly once, after the last `participant`/`api`/`view` declaration.
   - User source cannot contain `commit`, `exit` or `init`.
8. *`match` is exhaustive.*
   It lowers to Reach's `.match`, whose exhaustiveness and non-redundancy checks Reach performs.
   The lowering never adds an implicit `default`.
9. *Existing syntaxes are unaffected.*
   Every existing `.rsh` and `.rmo` golden stays byte-identical, and `Rmo.hs` is unchanged.

**Refusals** (each `RP0014`, raised during lowering, which is before evaluation, verification or any artifact is written, with a message that names the alternative):
- `commit`, `exit`, `init`, `assume`, `unstrict`, `var`, and any assignment `x = e` outside `loop`'s `next`.
- `setOptions` with `verifyArithmetic` or `verifyPerConnector` keys.
  Other options, such as `connectors`, are allowed.
- Shadowing a binding in the same or an enclosing function scope.
- Direct self-recursion in `fn`.
  Mutual recursion is caught by Reach's existing depth limit, `Err_RecursionDepthLimit`.
- A refinement type inside a function type, such as `(x: {v: UInt | v > 0}) -> ...` in an `interface` or as a `Fun`-typed value.
  It would lower to an `assume`, so it is refused.
  Users must instead `check` published values in consensus.
- `match` with nested patterns, guards, or patterns over non-`Data` values.
  These are refused in v1 and listed on the roadmap.
- Duplicate constructor names in one module.
  Constructors are module-level bindings.
- Use of a bare constructor whose type is not defined or imported in the module.
- `publishes`/`pays` inside an `if` or `match` branch.
  Branching protocols are expressed with `loop` or `reduce`; branching steps are on the roadmap.
- `next` outside the last consensus block of a `loop` body.
  `loop` outside a consensus block.
- Identifiers containing `$`, which is reserved for lowering, and identifiers that are JavaScript reserved words.
- Unary minus, float literals, bitwise operators, chained comparisons, and compound assignment.
- A first line other than `verum <version>`.

**Failure behaviour**:
- Lowering is a pure function from source text to `Either VerumError String`.
  It has no I/O, no partial output, and no cache.
  A failure part-way produces nothing, and the parser raises `RP0014` before evaluation starts.
- Verification failures and evaluator errors in lowered code are reported by the existing pipeline at the `.verum` line (invariant 2).
  Under `reach sol`, a failure emits nothing, as today: Verum inherits verified-or-absent without change.
- If a later Reach change alters a lowering target's behaviour, the step 1 target goldens fail in CI before any Verum golden passes with a changed meaning.

**Simpler alternative rejected**:
1. *Extend `.rmo` with ADTs and protocol syntax.*
   `.rmo` is Python-shaped and statement-oriented.
   Its AST is tied to its indentation layout (`ELamBlock Int` holds an index into `ll_lams`).
   Making it functional and structure-checked would be a rewrite carrying the label of an extension, and it would put `.rmo`'s goldens at risk.
2. *Translate text to text without an AST, the way `Rmo.hs` does.*
   Verum's safety rules (mode tracking, inserting the structural calls, rejecting shadowing and recursion, keeping annotations out of positive positions) need scope and structure.
   An explicit AST with four small modules is easier to review than string rewriting.
   The AST is also the seam for a later frontend that emits IR directly (see Notes).
3. *Build a new compiler, type checker and verifier.*
   That would throw away the existing soundness evidence.
   Lowering onto Reach is the smallest change that gives a new language with the same proofs.
4. *Generate the parser from `Verum.g4`.*
   ANTLR has no Haskell target, and doing so would add a Java build dependency in front of the verifier.
5. *Lower result annotations with `Refine` on a `Fun` type.*
   Reach treats function-type ranges as positive positions, which means `assume`: unsound for user claims.
   Value-level `is` on the returned value is an assert.

## Implementation Plan
### Phase 1: Foundation
Pin down the lowering targets in Reach with `.rsh` goldens.
Write `Verum.g4` and the EBNF in the `Verum.hs` header.
Add `RP0014`, the parser hook and test discovery.
Write the lexer and the AST.
At the end of this phase, `verum 0.1` followed by `assert(1 + 1 == 2)` compiles end to end.

### Phase 2: Core Implementation
1. The expression language: modules, imports, `let`, `fn` with checked annotations, records, ADTs and constructors, `match`, `if` expressions, lambdas, pipelines, operators, refinement types, and every expression-level refusal.
2. The protocol layer:
   - `protocol`, `participant`, `api`, `interface`;
   - `at`/`each` blocks, `reveal`;
   - `publishes`/`pays` with `paying` and `within ... else`, and consensus blocks;
   - `transfer ... to`, `require`/`check`;
   - `loop`/`next`, `reduce` (`parallelReduce` with `on` cases, `on api`, `timeout`);
   - mode tracking and insertion of the structural calls.
3. Goldens for every construct and every refusal.

### Phase 3: Integration
Ports of the three examples, with identical ABIs, and the new escrow example.
Grammar conformance in CI, the `TASTY_PATTERN`s, the language guide, `RP0014` docs, the changelog, the `scripts/reach-sol` fix, and the `AGENTS.md`/`manifest.yml` entries.

## Step by Step Tasks
IMPORTANT: Execute every step in order, top to bottom.

### 1. Pin down the Reach lowering targets with `.rsh` goldens
Add `hs/t/y/verum_targets_*.rsh` files.
Each holds exactly the shape the lowering will emit, restricted to `connectors: [ETH]`:
- `verum_targets_is.rsh`: `const f = (a$arg) => { const a = is(a$arg, Refine(UInt, (x) => x > 0)); return is(a + 1, Refine(UInt, (r) => r > 1)); };`, called with a literal and with a published value.
  Add a twin file in `hs/t/n` where a call violates the refinement; it must report an assertion failure, not succeed.
  This proves that value-level `is` is an assert both on entry and on return.
- `verum_targets_match.rsh`: `.match` inside `(() => { const m$1 = e; return m$1.match({...}); })()` in a pure and in a consensus context, with Null and Object payloads and `default: (_) => ...`.
- `verum_targets_steps.rsh`: two `only` blocks for one participant, where the second reads a local from the first; `init()`, `commit()` and `exit()` placed where the lowering will put them; `while` whose body starts with `commit()` and ends with `[state] = e; continue;`.
- `verum_targets_reduce.rsh`: `parallelReduce` with `.case`, `.api_` and `.timeout` in the shape the lowering emits.
- `verum_targets_arith.rsh`: `setOptions({ verifyArithmetic: true })` as the first statement of the app; the golden shows the arithmetic theorems are counted.

Run `cd hs && make hs-test-accept HS_TEST_ARGS='-p verum_targets'` and review each `.txt`.
If a target does not behave as documented, change the lowering design in this spec before going on, and note the change in the PR.

### 2. Write the grammar (`Verum.g4` and module-header EBNF)
- Write `hs/grammar/Verum.g4`, a combined grammar.
  Newlines are `NL` tokens that separate items.
  A line continues when it ends in a binary operator, `,`, `(`, `[` or `{`, or when the next line begins with `|>`, `.`, `else`, `invariant`, `while`, `paying`, `within` or `on`.
  `//` starts a line comment.
- Cover these constructs:
  - **Module:** `verum VERSION`; `import "p" (a, b)`; `import "p" as X`; `pub` prefix.
  - **Bindings:** `let pat = e`; patterns are names, tuples `(a, b)`, records `{ a, b }`, and `_`.
  - **Functions:** `fn f(a: T, b: T) -> R = e`, `fn f(...) -> R { items; e }`; lambdas `fn(a) => e` and `fn(a) { ... }`.
  - **Types:**
    - `type T = <type>`;
    - ADTs `type T = A | B(U) | C { f: U }`;
    - records `{ f: U }`;
    - refinements `{ x: U | pred }`;
    - function types `(T, U) -> R`;
    - unit `()`;
    - applications such as `Maybe(UInt)`, `Bytes(32)` and `Array(UInt, 5)`.
  - **Expressions:**
    - literals: decimal and hex integers with `_`, `"strings"`, `true`/`false`, and `()`;
    - names and `Module.name`;
    - calls, field access, indexing;
    - tuples, arrays `[a, b]`, records `{ f: e }`, and record update `{ ..r, f: e }`;
    - constructors `A`, `B(e)`, `C { f: e }`;
    - `if c { e } else { e }` and `match e { Pat => e ... }`;
    - pipelines `e |> f(args)`;
    - operators, from loosest to tightest: `or`, `and`, `not`, comparisons (non-associative), `+ -`, `* / %`.
  - **Protocol:**
    - `interface I { field: T ... ..Base }`;
    - `protocol name { decls; steps }`;
    - `participant P { ... }` and `api A { f: (T) -> R }`;
    - `at P { items }` and `each [P, Q] { items }`;
    - `P publishes x | (x, y) [paying e] [within e else e] [{ items }]` and `P pays e [within ...] [{ ... }]`;
    - `transfer e to e`;
    - `let x = loop (s = e) invariant e while e { items }` and `next e`;
    - `let x = reduce (s = e) invariant e while e { on P [when e] publishes ... -> e ...; on api A.f(args) => fn(k) { ... }; timeout e => { ... } }`.
- Write the same grammar as EBNF in the header of `hs/src/Reach/Verum.hs`, alongside the lowering of each construct.
- Write `hs/grammar/verum-syntax-negatives.txt`, which is populated as the negative goldens are added.

### 3. Hook `.verum` into the parser, errors and test discovery
- In `hs/src/Reach/Parser.hs`, add `Err_Parse_Verum String` with code `14` and `show (Err_Parse_Verum s) = s`.
  In `gatherDeps_file`, add a `.verum` case next to `.rmo`, using the same `expect_thrown` position, so that `.verum` and `.rsh`/`.rmo` files can import each other.
- Add `".verum"` to the extension lists in `Test_Compiler.hs` and `Test_Eval.hs`.
- Add `## {#RP0014} RP0014` to `docs/src/rsh/errors/index.md`, with semantic newlines, a failing example (`x = x + 1`, "values are immutable; use `loop ... next`") and the fix.
- Add `hs/t/n/Err_Parse_Verum.verum`.
- Run `cd hs && rm -f src/Reach/Version.hs && make expand && make hs-build`.

### 4. Implement the lexer and AST
- `Verum/Lexer.hs`: tokens with line and column, `NL` handling and continuation rules exactly as in `Verum.g4`.
  It refuses float literals, `$` in identifiers, JavaScript reserved words used as identifiers, and unterminated strings.
- `Verum/Syntax.hs`: AST types in which every node carries the line it starts on.
  Make invalid structure hard to represent: for example, `Protocol` holds `[Decl]` and `[Step]` as separate fields, so the parser cannot put a declaration after a step, and `next` exists only in the type for loop-body consensus blocks.

### 5. Implement the parser and structural refusals
- Write `Verum/Parser.hs`, a Parsec parser over the token stream that follows `Verum.g4` rule for rule.
- Refuse the structural cases listed under Refusals:
  - declaration order;
  - `next` placement;
  - `loop` outside consensus;
  - `publishes` inside `if`/`match`;
  - nested and guarded patterns;
  - `commit`/`exit`/`init`/`assume`/`var`/assignment.
- Each refusal gives `RP0014` with line, column and an alternative.

### 6. Implement the lowering for the expression language
- In `Verum/Lower.hs`, write a printer that keeps line numbers, modelled on `Rmo.hs`'s `Out`.
  Every binary and unary operation and every ternary is printed in full parentheses.
  `and`/`or`/`not` become `&&`/`||`/`!`.
  `/` is kept, since `UInt` division truncates and the language guide says so.
- Lower each construct:
  - **`let`:** `const`, with tuples as arrays.
  - **`fn`:**
    - `const f = (a$arg, b$arg) => { const a = is(a$arg, T); ...; return is(<body>, R); };`;
    - without annotations: plain parameters, so lambdas need none;
    - top-level `fn` parameters require annotations.
  - **`pub`:** `export`.
  - **Types:**
    - an ADT `type T = A | B(U) | C { f: U }` becomes `const T = Data({ A: Null, B: U, C: Object({ f: U }) });` followed by constructor bindings: `const A = T.A();`, `const B = T.B;`, `const C = T.C;`;
    - records become `Object({...})`;
    - refinements become `Refine(U, (x) => pred)`;
    - function types become `Fun([...], R)`, refused if they contain a refinement;
    - `()` becomes `Null`.
  - **Constructors:** `C { f: e }` becomes `C({ f: e })`.
  - **`match`:** becomes `(() => { const m$N = e; return m$N.match({ A: () => { return ...; }, B: (v) => { ... }, C: ({ f }) => { ... }, default: (_) => { ... } }); })()`.
    `m$N` uses a counter per module.
  - **`if` expressions:** become ternaries.
    A branch with `let` items becomes an immediately invoked arrow function.
  - **Pipelines:** `e |> f(a)` becomes `f(e, a)`, with the piped value as the first argument, matching Reach's collection-first library (`Array.map(arr, f)`).
  - **Record update:** `{ ..r, f: e }` becomes `{ ...r, f: e }`.
- Implement the semantic refusals:
  - a scope table for shadowing;
  - a check for direct recursion;
  - a check that constructors are unique;
  - a check that no refinement appears in a `Fun` type;
  - a check that `setOptions` keys are allowed.
- Have `lowerVerum` assert that the output has exactly `max 1 (lines src)` lines.
  If it does not, raise an internal `RP0014`, never emit misaligned text.

### 7. Implement the lowering for the protocol layer
- Track the mode (Step, Consensus, Local) while walking the protocol.
- Lower each construct:
  - **`protocol name { ... }`:** becomes `export const name = Reach.App(() => { setOptions({ verifyArithmetic: true }); ...`.
    `init();` is printed on the line of the last declaration.
    `exit(); });` is printed on the closing `}` line when the mode there is Step.
  - **`participant P { ... }`:** becomes `const P = Participant("P", { ... });`.
  - **`api A { ... }`:** becomes `const A = API({ ... });`.
  - **`interface`:** becomes an object of types, with `..Base` lowered to `...Base`.
  - **`at P { items }`:** becomes `P.only(() => { ... });`.
  - **`each [P, Q] { ... }`:** becomes `each([P, Q], () => { ... });`.
  - **`reveal(e)`:** becomes `declassify(e)`.
  - **`P publishes (x, y) paying e within d else h { items }`:** becomes `P.publish(x, y).pay(e).timeout(relativeTime(d), () => h);`, then the items in Consensus mode, then `commit();` on the closing `}` line.
    A publish without a block emits `commit();` immediately.
  - **`P pays e`:** becomes `P.pay(e)`.
  - **`transfer a to b`:** becomes `transfer(a).to(b);`.
  - **`loop`:** `let x = loop (s = e) invariant I while C { body }` becomes `var s = e; invariant(I); while (C) { commit(); ...body...; s = <next e>; continue; } const x = s;`.
    `commit();` goes at the start of the body because the body's first item is in Step mode.
    `const x = s;` goes on the closing `}` line.
    `s` is renamed `s$loop` when `x` and `s` are the same name, so that invariant 6 holds without shadowing.
  - **`reduce`:** becomes `parallelReduce(e).invariant(I).while(C)`, followed by `.case(...)` for each `on P ...`, `.api_(A.f, (args) => { ... })` for each `on api ...`, and `.timeout(relativeTime(d), () => { ... })`.
- **Scoping:** `at` blocks and consensus blocks are *phases, not scopes*.
  Bindings made in a consensus block stay visible after its inserted `commit()`, and a participant's `at` bindings stay visible in that participant's later `at` blocks, as in Reach.
  `fn`, lambda, `if` and `match` arm bodies *are* scopes.
  The language guide states this rule, and `verum_protocol` exercises it (in the rps port, `outcome` is used after the block that binds it).
- Have refusals raised while lowering protocols carry the line of the step that broke the rule.

### 8. Add golden tests for every construct and refusal
- Add the positive files in `hs/t/y/`: `verum_core`, `verum_adt`, `verum_refine`, `verum_protocol`, `verum_loop`, `verum_reduce`, `verum_lib` plus `verum_from_rsh.rsh` (an `.rsh` file importing a `.verum` library).
  Each declares `connectors: [ETH]` so that CI can run it.
  `verum_core` includes precedence assertions that hold only under Verum's precedence, such as `assert(not 1 == 2)` (meaning `not (1 == 2)`) and `assert(1 + 2 * 3 == 7)`.
  `verum_refine` shows a refinement proved at a call site and on a return.
- Add one negative file per refusal in `hs/t/n/`, as listed under Negative Cases.
  Add `verum_verify_line.verum`, which has a failing `assert` inside a `match` arm inside a consensus block; the golden must name its `.verum` line.
- Run `cd hs && make hs-test-accept HS_TEST_ARGS='-p verum'`.
  Review every `.txt` by hand, then run the full `make hs-test`.

### 9. Port the examples and add the escrow example
- Port `rps-7-loops`, `rsvp` and `parallelReduce-api-counter` to `examples/*-verum/index.verum`.
- For each pair, run `reach sol` on both and compare the ABIs.
  The original needs `setOptions({ verifyArithmetic: true })` added in a scratch copy.
  `diff <(jq -S . orig/build/index.main.abi.json) <(jq -S . port/build/index.main.abi.json)` must be empty.
  If an original fails arithmetic verification, the port must also fail at the corresponding line.
  Record this, and fix both or choose a different example, noting the decision in the PR.
- Record the verified `Checked N theorems` output in each port's `index.txt`.
- Write `examples/escrow-verum/index.verum`: a buyer/seller/arbiter escrow using:
  - `type State = Funded | Released | Refunded`;
  - a refined amount type `{ a: UInt | a > 0 }`;
  - `match` on the arbiter's decision;
  - a record for the terms;
  - a pipeline;
  - `reduce` with an `api`.
  It must verify under `reach sol`.
- Measure the size of each port against its original (non-blank, non-comment lines and tokens) and report the figures in the PR.
  This is evidence for the simplicity goal, not a gate.
- Fix the `scripts/reach-sol` listing to strip any extension (`${base%.*}`).

### 10. Add the ANTLR grammar conformance check
- Write `scripts/check-verum-grammar.sh`.
  It creates a Python venv in a temp dir and installs pinned `antlr4-tools` and `antlr4-python3-runtime`, at the same 4.13.x version, which is also passed to `antlr4 -v`.
  It generates a Python3 parser from `hs/grammar/Verum.g4`.
  It requires that every `hs/t/y/*.verum` and `examples/*-verum/*.verum` parses, and that every file in `verum-syntax-negatives.txt` fails to parse.
  Semantic refusals, such as shadowing, are out of the grammar's scope.
- Document at the top of the script that it needs Java 11 or later.

### 11. Wire up CI, docs and agent configuration
- In `.github/workflows/ci.yml`:
  - Add `/verum/` to the `sol-tests`, `example-tests` and accept-step `TASTY_PATTERN`s.
  - Add `/rmo/` as well if those tests run without `goal`; otherwise record it as a follow-up.
  - Add a `verum-grammar` job: `actions/setup-java` (17), `actions/setup-python`, then `scripts/check-verum-grammar.sh`.
- Write `docs/src/guide/verum/index.md` with semantic newlines.
  Cover the principles (simple, functional, safe), a tour, how each construct lowers, the safety rules and why each exists (especially the `assume` trap), the refusal table, how to read a counterexample at a `.verum` line, and the roadmap.
  Link it from the getting-started guide and the README's "New here?" paragraph.
- Add an entry to `docs/src/changelog/index.md`.
  Bump `VERSION` only if the release owner decides to.
- In `AGENTS.md` and `manifest.yml`, add `hs/src/Reach/Verum*` and `hs/grammar/` to Navigation.
  Add them to Risk Areas as **High**, because they decide what the verifier sees.

### 12. Run the validation commands
- Run every command in `## Validation Commands`.
  Put the exact outcomes in the PR description, together with the ABI-equality results and the size table from step 9.

## Testing Strategy
### Unit Tests
- Lowering goldens are the unit tests: each `hs/t/y/verum_*.verum` file exercises one construct group, and each `hs/t/n/verum_*.verum` file exercises one refusal.
  A golden records the compiler output, which includes the reported `.verum` line.
- The target goldens (`verum_targets_*.rsh`) pin the Reach behaviour the lowering depends on.
- An HSpec test in `hs/test/Reach/` calls `lowerVerum` directly on small inputs.
  It requires the output line count to equal the input's, and requires that the output never contains `assume` or `Refine` inside a `Fun(`.
  It runs over every `.verum` file in the corpus.

### Integration Tests
- `make hs-test` runs everything, with no existing golden changed.
- Cross-imports work: an `.rsh` file imports a `.verum` library, and a `.verum` file imports an `.rsh` module.
- Each faithful port's ABI equals its original's ABI under `reach sol`, and every port and the escrow example report `vr_verified: true` and `vr_verifyArithmetic: true`.
- `examples/verified-solidity/foundry-test/run.sh` still passes.
- `scripts/check-verum-grammar.sh` passes on the whole corpus.

### Negative Cases
- Inv. 1, precedence: `assert(not 1 == 2)` must verify, which holds only under `not (1 == 2)`.
  Without full parentheses, JavaScript's `!1 == 2` would make the golden fail.
- Inv. 2, line numbers: `verum_verify_line.verum` has a failing assertion in a `match` arm on line K.
  The golden must name line K.
- Inv. 3: `verum_setoptions_arith.verum` contains `setOptions({ verifyArithmetic: false })` and must give `RP0014`.
  An overflow-prone program (`verum_overflow.verum`, `a * b` on two unconstrained published `UInt`s) must fail verification with an arithmetic counterexample, which shows the option really is on.
- Inv. 4: `verum_refine_fun.verum`, a refinement in an interface function type, must give `RP0014`.
  The HSpec corpus test finds no `assume` and no `Refine` inside `Fun(` in any lowered output.
- Inv. 5: `verum_annot_wrong.verum` passes `true` to `x: UInt` and must give a compile-time type error at the call line.
  `verum_refine_violate.verum` calls `f(0)` where `f` requires `{ x: UInt | x > 0 }` and must fail verification.
  `verum_refine_return.verum` has a function declared `-> { r: UInt | r > 10 }` that returns 5 and must fail verification.
  If annotations were decorative, these would compile.
- Inv. 6: `verum_assign.verum` (`x = x + 1`) and `verum_var.verum` must both give `RP0014`.
- Inv. 7:
  - `verum_commit.verum` (explicit `commit()`) and `verum_exit.verum` must give `RP0014`.
  - `verum_decl_after_step.verum` must give `RP0014`.
  - `verum_next_outside.verum` (`next` outside a loop's last consensus block) must give `RP0014`.
  - `verum_publish_in_if.verum` must give `RP0014`.
  - `verum_protocol` goldens show the lowered program compiles, which shows the inserted calls are placed correctly.
- Inv. 8: `verum_match_missing.verum` leaves out a variant and must give Reach's exhaustiveness error at the `match` line, not compile.
  `verum_match_nested.verum` (a nested pattern) must give `RP0014`.
- Inv. 9: `git diff --stat` on existing `hs/t/**/*.txt` is empty, and `git diff hs/src/Reach/Rmo.hs` is empty.
- Other refusals, one golden each:
  - `verum_shadow.verum`;
  - `verum_recursion.verum` (direct recursion);
  - `verum_ctor_dup.verum`;
  - `verum_ctor_unknown.verum`;
  - `verum_dollar.verum`;
  - `verum_reserved.verum` (`function` used as a name);
  - `verum_neg.verum` (unary minus);
  - `verum_float.verum`;
  - `verum_bitwise.verum`;
  - `verum_chain.verum` (`a < b < c`);
  - `verum_header.verum` (missing `verum 0.1`);
  - `verum_assume.verum`.
  For every refusal golden, the output contains no `Verifying` line, which proves the refusal happened before the verifier ran.

### Edge Cases
- An empty file, or a file with only comments: `RP0014` about the header.
- No trailing newline, or CRLF line endings: the line count still matches.
- `//` inside a string is not treated as a comment.
- Multi-line expressions under each continuation rule: a trailing operator, an open bracket, a leading `|>`/`.`/`else`/`invariant`/`while`/`paying`/`within`/`on`.
- `loop` whose result name equals its state name (`let outcome = loop (outcome = DRAW)`), which needs the `s$loop` renaming.
- A `match` arm whose result is a record (`A => { f: 1 }`), compared with one whose result is a block.
- An ADT where every variant is Null (an enum), and one where a variant has a single non-Object payload (`B(UInt)`).
- `Maybe(UInt)` used through a type alias (`type MU = Maybe(UInt)`, then `MU.Some(5)`): built-in generic types are not given bare constructors.
- A `publishes` with no `paying`, no `within` and no block (an immediate `commit()`), compared with all three together.
- A protocol whose last step is consensus that ends with a `transfer` (the inserted `commit()` comes before `exit()`).
- Two protocols in one module, each with its own inserted `setOptions`/`init`/`exit`.
- `#!`-style and unknown `verum` versions: `verum 0.2` is passed through as `'reach 0.2'`, so the existing version check reports it.

## Acceptance Criteria
1. The step 1 target goldens exist and pass.
   The `is`-violation twin in `hs/t/n` reports an assertion failure.
   This fails if any target behaves differently from what this spec's lowering assumes.
2. `cd hs && make hs-test` passes.
   Every construct in step 2 has a positive golden.
   No existing `.rsh` or `.rmo` golden changed, and `Rmo.hs` is unchanged.
   This fails on any regression or missing construct golden.
3. Every refusal in `## Contract` has an `hs/t/n` golden showing `RP0014` at the correct `.verum` line, and none of those outputs contains `Verifying`.
   `RP0014` is documented, and the error-code coverage test passes.
   This fails if any refused construct reaches the evaluator.
4. The safety invariants hold:
   - The HSpec corpus test finds no `assume` and no refinement inside `Fun(` in any lowered output, and every output's line count equals its input's.
   - `verum_overflow`, `verum_refine_violate` and `verum_refine_return` all fail verification.
   - `verum_annot_wrong` fails type checking.
   - Every Verum `verify.json` has `vr_verifyArithmetic: true`.
   This fails if any of these compiles or verifies when it should not.
5. A failing assertion inside a Verum `match` arm in a consensus block is reported at its `.verum` line (`verum_verify_line`).
   This fails if the line differs.
6. For each of rps, rsvp and api-counter, `reach sol` on the Verum port produces an ABI identical to the original's, after `jq -S` normalisation.
   The port verifies with `vr_verified: true`, and `examples/escrow-verum` verifies.
   This fails on any ABI difference or verification failure.
   The PR also reports the size comparison, which is informational.
7. `scripts/check-verum-grammar.sh` exits 0: every accepted corpus file parses with `Verum.g4`, and every listed syntax negative is rejected.
   This fails on any mismatch.
8. CI runs the `verum` goldens and the `verum-grammar` job, and both pass.
   `docs/src/guide/verum/index.md` exists and is linked from the getting-started guide and the README.
   The changelog has an entry.
   `AGENTS.md` and `manifest.yml` list `hs/src/Reach/Verum*` and `hs/grammar/` as High risk.
   This fails if any is missing or red.

## Validation Commands
Execute every command to validate the feature works correctly with zero regressions.

- `cd hs && rm -f src/Reach/Version.hs && make expand`: regenerates the generated files (see the mo hazard in CLAUDE.md).
- `cd hs && make hs-build`
- `cd hs && make hs-test HS_TEST_ARGS='-p verum'`: the Verum and target goldens.
- `cd hs && make hs-test`: the full suite, with zero regressions.
- `cd hs && make hs-format && git diff --exit-code -- src test`: checks ormolu formatting (needs LLVM locally).
- `git diff --exit-code hs/src/Reach/Rmo.hs`
- `git diff --exit-code -- $(git ls-files 'hs/t/*.txt')`: no existing golden changed.
- `for p in rps rsvp api-counter; do REACH_DOCKER=0 ./reach sol examples/$p-verum/index.verum && jq -e '.vr_verified and .vr_verifyArithmetic' examples/$p-verum/build/index.main.verify.json; done`
- The ABI comparison from step 9 for each pair: `diff <(jq -S . <orig>/build/index.main.abi.json) <(jq -S . examples/<p>-verum/build/index.main.abi.json)`.
- `REACH_DOCKER=0 ./reach sol examples/escrow-verum/index.verum`
- `REACH_DOCKER=0 ./reach sol examples/verified-solidity/index.rsh && examples/verified-solidity/foundry-test/run.sh`: checks that the existing path is unaffected.
- `scripts/check-verum-grammar.sh`

## Work Breakdown
**Complexity**: L.
- 12 steps.
- 16 entries under New Files, several of which are sets of files.
- Subsystems: the compiler frontend (`hs/src/Reach/`), golden tests and examples, CI, and docs.
- One external integration: the ANTLR toolchain.
- No High-rated risk area is modified.

The plan is not XL: it modifies no High-rated area and needs no rollout plan.
The `reach-sol` Rust host crate is a separate spec (`specs/reach-sol-rust-crate.md`).

**Recommended tickets**: 6

**Project**: Verum language

| # | Title | Type | Scope | Domain | Priority | Depends On | AC |
|---|---|---|---|---|---|---|---|
| 1 | Pin Reach lowering targets for Verum with `.rsh` goldens | chore | Step 1: `verum_targets_*` goldens and the `is`-violation twin. Ships: regression guards for the Reach behaviour Verum relies on. | backend | 1 | — | 1 |
| 2 | Add the Verum grammar, parser hook and expression language | feature | Steps 2–6, and step 8 for expression goldens and refusals: `Verum.g4` plus EBNF, `RP0014`, lexer, AST, parser, expression lowering, the HSpec corpus test, and CI `TASTY_PATTERN` for `/verum/`. Ships: pure Verum modules (types, ADTs, match, refinements, pipelines) that compile and verify. | backend | 1 | 1 | 2, 3, 4 |
| 3 | Add the Verum protocol layer with automatically inserted structural calls | feature | Steps 7–8 for protocol goldens and refusals: participants and APIs, `at`/`each`, `publishes`/`pays`, consensus blocks, `loop`/`next`, `reduce`, and insertion of `init`/`commit`/`exit`/`setOptions`. Ships: complete Verum protocols. | backend | 1 | 2 | 3, 4, 5 |
| 4 | Port rps, rsvp and api-counter to Verum and add the escrow example | feature | Step 9: ports with identical ABIs, escrow example, size table, `scripts/reach-sol` listing fix. Ships: worked examples proving the translations are faithful. | backend | 2 | 3 | 6 |
| 5 | Enforce `Verum.g4` against the corpus in CI | chore | Step 10 and the `verum-grammar` CI job. Ships: a normative grammar that cannot drift. | ci-cd | 2 | 3 | 7 |
| 6 | Document Verum and register it as a high-risk area | chore | Steps 11–12: language guide, links, changelog, `AGENTS.md`/`manifest.yml`, validation sweep. Ships: discoverable docs. | docs | 3 | 4, 5 | 8 |

## Notes
- **Dependencies:** no new Haskell dependency (Parsec is already in use).
  CI-only: pip `antlr4-tools` and `antlr4-python3-runtime` (pinned), plus Java 17 through `actions/setup-java`.
  `antlr4-tools` downloads the ANTLR jar from Maven Central at run time, so pin its version with `-v` and consider checking the jar's SHA-256.
- **ANTLR facts, checked on 2026-12-21** at github.com/antlr/antlr4 and `doc/targets.md`: there are 10 official targets, none for Rust or Haskell, and the tool needs Java 11 or later.
- **Human review (R3):** `Lower.hs`, especially the `is` lowering, the placement of inserted calls, mode tracking and the refusal checks, needs review by someone who did not write it.
  The step 1 target goldens should be reviewed with it, because they are the contract with Reach.
- **What lowering cannot add:** Verum's semantics are bounded by Reach's core.
  - Generics beyond the built-ins (`Maybe`, `Either`, `Array`) are not possible.
  - Recursion beyond the compile-time depth limit is not possible.
  - Unbounded data structures beyond `Map` and `Set` are not possible.
  For a contract language this boundary is an asset: everything Verum can express, the verifier can check.
- **Escape hatch:** anything v1 does not cover can be written in an `.rsh` module and imported, including `fork`, views, events, token minting, remote calls and `ContractCode` companions.
  (Since then, `fork`, views and events have their own syntax, and `remote` works in `.verum` files, except to send ether.)
  The verifier still checks the whole program.
- **Roadmap** (each item is its own spec):
  1. **v1.1:** nested and guarded patterns, by desugaring into nested `.match` and ternaries; `fork` as `race { on Alice ... ; on Bob ... }`; `view` and `event` declarations; branching steps inside `match` arms.
  2. **Editor support:** generate a TypeScript parser from `Verum.g4` for `vsce/` (syntax highlighting, diagnostics).
  3. **Direct IR frontend:** lower the Verum AST straight into Reach's evaluator input instead of `.rsh` text.
     This removes the round-trip through text and allows Verum-native error messages.
     It needs a stable interface into `Reach.Eval`, which does not exist today.
  4. **Verum-native type checker:** checks before lowering, giving better error messages.
     It would not be a soundness component, because Reach remains the authority.
- **Rust host binding:** the `reach-sol` crate from the earlier Rust plan now lives in `specs/reach-sol-rust-crate.md`.
  It works unchanged with `.verum` sources, because it drives `reachc --sol` on any source file.
- A gap that exists today: CI runs no `.rmo` goldens.
  Ticket 2 adds `/rmo/` if those tests run without `goal`.

## Implementation deviations
Recorded when the plan was implemented (2026-12-21).
Each changes the plan as little as possible.

1. **`within t` takes a time argument (`absoluteTime(deadline)`) instead of a delta.**
   `relativeTime` always fails arithmetic verification, which Verum makes mandatory.
   So lowering `within d` to `relativeTime(d)` would make every timeout unverifiable.
   The curated `examples/verified-*` use guarded absolute deadlines, and Verum now does the same.
2. **The ports are `verified-rps`, `verified-escrow` and `verified-fee-splitter`,** not `rps-7-loops`, `rsvp` and `parallelReduce-api-counter`.
   The originals named in the plan fail arithmetic verification under `reachc --sol`, with 21, 31 and 1 failures respectively, which makes ABI equality meaningless.
   The `verified-*` programs pass `--sol`.
   The new functional showcase is `examples/arbiter-escrow-verum`; `escrow-verum` is the port.
3. **ABI equality is measured modulo compiler-generated names.**
   Reach numbers parameter names (`vNNN`) and output events (`_reach_oe_vNNN`) by binding.
   Any edit to a program renumbers them, including edits to the `.rsh` original.
   The comparison normalises those two name patterns.
   Function names, input and output types, and selectors must match exactly.
4. **`loop` and `reduce` bind their state names directly** (`loop (outcome = DRAW) ...`, with `outcome` visible after the loop), rather than through `let x = loop ...`.
   This removes the `s$loop` renaming.
5. **`call` was added** (`call A.f(x) checking { } paying e as k { ... }`), and so was **`checking { ... }`** on `publishes` and `pays`.
   The escrow, rps and fee-splitter ports need them.
   `checking` lowers to Reach's `.check` in both places; for `call`, Reach documents it as assumed of honest callers *and* required by the contract.
   So `checking` is always enforced on-chain, and the lowering never emits `assume`.
   `within` on `call` is refused, because Reach's `call` has no `.timeout`.
6. **`check(...)` is allowed in `at` blocks.**
   In a local step Reach expands it to a frontend-enforced assumption about the participant's own input (the honest frontend raises if it is false).
   The bare identifier `assume` is still refused.
   Invariant 4 holds: the lowering never emits `assume`, and no annotation becomes one.
7. **Implemented after the first release:** timeout handlers written as blocks, and `reduce` cases and time limits.
   - A block handler, `within t else { steps }`, lowers to `.timeout(t, () => { steps; exit(); })`.
     Its steps are lowered as a protocol body is: in step mode, with `commit()` inserted, ending with `exit()` at the closing brace, as `closeTo` does.
     Reach continues a timeout block like the enclosing function, so ending the program is what keeps the two branches' states compatible.
     `next` in it is refused.
   - `reduce` cases and time limits were implemented later, with these choices:
   - A participant case is `on P { local } publishes xs when e paying p { ...; next s }`, lowered to `.case(P, () => { local; return { msg, when }; }, (xs) => p, (xs) => { ...; return s; })`.
   - Such a case has no `checking`.
     Reach's `.case` puts the pay function before the consensus function, so a `checking` block written before `paying` would land on a later line than its source.
     A case's `check`s go first in its block instead, where they are required in consensus.
     Reach's own `CHECK_EXPR` is not used: it takes no parameters, so it cannot check the published value.
   - The time limit is written inside the `reduce`'s braces, after the last case: `within t else P publishes () { ...; next s }`, lowered to `.timeout(t, () => { P.publish(); ...; return s; })`.
     Without a block it returns the state unchanged, like Reach's `.timeRemaining`.
   - `when` and `publishes` became continuation words, so `when` is no longer a valid name.
   - After an independent review, a `reduce` case or time-limit block (including `on api` cases) may not contain a `loop` or `reduce`, and a case's local block may not contain `at` or `each`.
     One race is one consensus step; a nested loop would add steps that wait on participants with no time limit.
8. **Unknown bare constructors are reported by Reach's unbound-identifier error (`RE0042`), not by `RP0014`.**
   The lowering cannot tell an imported name from an undefined one.
9. **Grammar layout:** `Verum.g4` parses the token stream *after* the layout pass, as Python's grammar does with INDENT/DEDENT.
   The rule is specified in the grammar's header and implemented by `Reach.Verum.Lexer.layout` and by `scripts/check-verum-grammar.py`, so the grammar stays target-neutral.
10. **Refusals added after the independent review.**
    The review found six inputs where the lowering verified a different program than the one written.
    1. A user function called in a participant field type ran `setOptions({ verifyArithmetic: false })` before `init()`.
    2. `assume` was accepted inside a type.
    3. A refinement reached a function type through a `let` or imported alias.
    4. `010` meant 8.
    5. A user-defined `reveal` was silently replaced.
    6. `fail()` lowered to `assume(false)`.

    Each is now refused with `RP0014`, and each has a `hs/t/n` golden and a lowering-spec case.
    The fix also reserves `setOptions` outside declarations, the step-builder members, `Refine`, `Fun` and the clause keywords.
    Only built-in types now take arguments in a type, and a type Verum cannot see counts as refined where refinements are refused.
    Returned expressions are parenthesised so that a pipe continued on the next line cannot be cut off by JavaScript's automatic semicolon insertion.
    Following Rust, a `{` after a condition opens a block, not a constructor record.
11. **Nested and guarded patterns, implemented after the first release** (they were refused in v1, see Non-goals).
    - Patterns nest (`Some(Circle(r))`, `C { f: p }`), match tuples, and take guards (`if e`); the first matching arm wins.
    - A match whose arms are one per constructor without guards keeps Reach's own `.match`, unchanged.
    - Otherwise each arm's guard and body become functions defined on the arm's own line, and the dispatch, a tree of `.match` calls that only calls them, is written on the line of the closing `}`.
      The tree may repeat calls, but every line keeps its source line.
    - Each `.match` in the tree lists only the constructors some arm names, plus `default` only when an arm has a wildcard there.
      So Reach's own coverage check still rejects a constructor no arm handles.
      Exhaustiveness is not decided by Verum and never assumed.
    - When every arm that could apply has a guard, Verum refuses the match, because there is no value to return when all the guards are false.
    - Inside a pattern a capitalised name is a constructor and any other name binds, so `type` refuses lowercase constructor names.
      At the top of an arm a bare name is still a constructor, as in v1 (changed by deviation 12).
      A lowercase constructor imported from an `.rsh` module would bind instead of match inside a pattern; that module boundary is not checked.
    - After an independent review: an arm the dispatch never calls is refused (this catches duplicate `_` arms, which Reach's `.match` would resolve to the last one, and a binding written where a constructor was meant, when an arm follows it); `_` keeps Reach's own `.match` only as the last arm; and tuple patterns are destructured through a parameter, so Reach checks their length against the value's.
12. **Literal patterns, implemented after nested patterns.**
    - A number matches a `UInt` equal to it and `true`/`false` match that `Bool`; the dispatch tests them with `is(o, UInt) == n` and `is(o, Bool) ? ... : ...`.
      The `is` matters: Reach's `==` compares values of different types and finds them unequal, so without it a number pattern on a `Bool` would silently never match.
    - Numbers compare by value, so a repeated literal (`0` then `0x00`) leaves its arm uncalled, and it is refused as unreachable.
    - A match on numbers needs an arm for the other values, and a match on a `Bool` must cover both; Verum refuses the rest, since Reach has no coverage check for them.
    - No string patterns: comparing `Bytes` is left to guards.
    - A lowercase bare name now binds at the top of an arm too (it was a constructor in v1; no program in the corpus used that).
      An independent review showed that a guarded one (`b if g => ...`) silently changed meaning when `b` was a lowercase constructor of an imported `.rsh` type, which Verum cannot see.
      So outside a match on literals (where the value is a `UInt` or `Bool`), such a name may only be the last arm, without a guard; there it catches exactly what the old constructor arm caught in any match that was accepted before.
      A lowercase name with a payload at the top of an arm is still a constructor, for `.rsh` types.
    - An `if` whose `else` block ends in another `if` with an `else` is now a value; three or more nested levels were refused before.
13. **`==` and `!=` require the same type on both sides.**
    - Reach's `==` (`polyEq`) compares values of different types and finds them unequal, so `b == 0` for a `Bool` was accepted and false.
    - `a == b` now lowers to `(((p$, q$) => p$ == is(q$, typeOf(p$)))(a, b))`, and `!=` likewise: each side is evaluated once, in order, and a mismatch is Reach's type error `RE0088`.
      Same-typed comparisons keep Reach's meaning, and the example ports verify with the same theorem counts.
    - Reach's own strict mode (`'use strict'`) would also type `==`, but it changes much else (unused names, conditionals), so it is not used.
    - Programs comparing values of different types are now refused; that includes a `Bytes(n)` compared with a string of another length, a `UInt256` with a plain number (which Reach found unequal even when the values were equal), a `Struct` with a record, and an `Array` with a tuple.
    - An independent review found the meaning of same-typed comparisons unchanged across the Verum corpus and example ports (lowerings with and without the closure compile to the same theorems), operands evaluated once and in order, and no name capture.
      Its one compatibility finding: types themselves (`typeOf(x) == UInt`) can no longer be compared, because `is` takes no type as a value; this is documented rather than special-cased.
      The type error's column refers to the generated Reach code, not the Verum source.
14. **`fork`, a race run once.**
    - `fork { cases; within t else h }` lowers to Reach's `fork().case(...).api_(...).timeout(...)`, with cases written and lowered as in `reduce` (the parser and lowering are shared), and `commit()` where the cases rejoin, at the closing `}`.
    - A case's block is one consensus step and a scope: no `loop`, `reduce`, `next` or steps, and nothing it binds is visible after the `fork`, since it does not exist on the other paths.
    - All cases rejoin, so every racing participant must have published before the `fork`; Reach's `RE0066` enforces it.
      Reach also allows cases that continue with steps and end the program, which lets a participant publish first in a `fork`; that form is left for later.
    - After an independent review: a one-case `fork` is refused, because Reach runs its case in the scope after the `fork`, so its names stay bound there, against Verum's scoping (it is a plain step anyway); and a participant's cases must be adjacent, since Reach groups only adjacent cases and otherwise fails with an internal name clash.
      The review found the `reduce` lowering byte-identical on all 96 other Verum programs, payments on the right case, checks required rather than assumed, and one `commit()` where the cases rejoin.
15. **`fork` cases that end the program.**
    - A case may continue with `then { steps }`, lowered inside the case's consensus function as `commit(); steps; exit();`, as a timeout block is; the steps see the case's names.
    - An ending case does not rejoin, so its participant may publish for the first time in it (Reach checks the participants of the rejoining cases only).
    - When every case ends, Reach is in step mode after the `fork`; Verum then inserts neither `commit()` nor the protocol's `exit()` there, and refuses anything after the `fork`.
    - `then` continues a line, like `else` and `when`, so it is reserved as a name; `reduce` cases refuse it.
    - The lowering test's frame check now counts one `exit()` per protocol, timeout block and `then` block, less one per `fork` whose cases all end.
16. **Views and events.**
    - `view V { fields }` and `events E { f(T, U), g() }` are protocol declarations, lowered to `const V = View("V", { ... })` and `const E = Events("E", { f: [T, U], g: [] })` before `init()`.
      `view` and `events` are contextual: elsewhere they remain ordinary names.
    - `V.f = e` sets a view field in a consensus block or function body (the contexts that allow map updates), lowered to `V.f.set(e)`; it is refused unless `V` is a declared view, so names stay immutable.
    - Events are emitted with ordinary calls, `E.f(a, b)`; Reach checks their arity and types and that they are emitted in consensus.
    - A refinement in a view or event field type is refused, as in interfaces, because Reach would assume it.
    - After an independent review: the declared views are reset for each protocol, since a later protocol could otherwise "set" a name of its own that happened to share a view's name (lowering to, say, `Participant.set`); and the guide notes that a view cannot be set inside a `reduce` case, where no commit follows in the same scope (Reach's `REP0001`).
      The review found view sets from local steps refused, refined view-function parameters asserted rather than assumed, view-function arithmetic checked, and the `--sol` ABI and report as expected.
17. **Editor parser (roadmap item 2).**
    - `vsce/server/src/verum/gen` holds the TypeScript parser ANTLR 4.13.2 generates from `Verum.g4`, committed so the extension builds without Java; `vsce/server/src/verum/syntax.ts` puts the layout rule in front of it (a third copy, after `Reach.Verum.Lexer.layout` and `scripts/check-verum-grammar.py`).
    - The language server checks `.verum` documents with it as they change and publishes the first syntax error; Reach completion, hover and background compilation stay `.rsh`-only.
      The extension registers the `verum` language (comments, brackets) and activates on `.verum` files.
    - `scripts/check-verum-editor-parser.sh`, run in CI's grammar job, checks that the generated files are what ANTLR produces (`--accept` regenerates them), that the extension builds, that the editor parser agrees with the corpus, and that no line prefix or one-token deletion of a corpus file makes it throw.
      The robustness check found that ANTLR's error recovery needs a token factory on the token source; without it a typo crashed the server.
    - Mutating the layout rule showed that the corpus did not exercise several continuation words or the bracket rule, so the Python check could not catch a mistake there either; `hs/t/y/verum_layout_continuation.verum` breaks a line where only each rule keeps it one item.
      The `)` and `]` continuations are not observable (a newline before them is inside a bracket, or the bracket is unbalanced and an error either way), nor is collapsing repeated newlines (the grammar accepts runs of separators).
    - The extension's TypeScript moves from 4.5 to 4.9 (the antlr4 runtime's typings are `.d.cts`, read from 4.7 on) and ts-loader from 9.2 to 9.6, which TypeScript 4.9 needs.
    - Syntax highlighting is not part of this; it stays on the roadmap.
    - After an independent review:
      - Full LL prediction is super-linear in nested `if ... else` (the statement and expression forms of `if` compete): 0.65 s at 30 levels, 7.7 s at 100, on every keystroke.
        The parser now runs SLL first, which is conclusive when it finds no error, and LL only on an error (SLL also reports errors in 6 of 11,722 edited corpus sources that LL accepts); when an `if` is more than 16 brackets deep, an SLL error is not rechecked and the file is left to the compiler with a warning.
        Checks are debounced (150 ms).
      - About 600 nested brackets overflowed the stack, and the server then showed no diagnostics at all; past 200 the file is now left to the compiler with a warning, and a stack overflow from other deep nesting (`not not ...`) gives the same warning.
      - Closing a `.verum` file clears its diagnostics.
      - These cases are in the corpus check's regression list.
      - Disagreements between `Verum.g4` and the compiler that existed before this change, now visible as editor diagnostics, are left for a follow-up and listed in the guide.
        The editor rejects what the compiler accepts: two declarations on one line without a separator, non-ASCII identifier letters, whitespace other than spaces and tabs, a carriage return in a string, and `verum 0.\n1`.
        The editor accepts what the compiler rejects: numbers like `01`, `1_` or `0x_`, `verum\t0.1`, `delete m\n[A]`, and a record constructor whose name is not declared (the Haskell parser looks names up).
    - Correction: the `vsce/package.json` merged with this change had been regenerated from the stale `base.package.json` by `build.package.json.js` run on its own, which dropped the `languages` contribution and the TypeScript and ts-loader ranges, lowered `engines.vscode` to `^1.43.0`, renamed the `reachide.relativePathToShellScript` setting the client and server read, and removed the `nanoid` dependency.
      It is restored with deviation 18, `base.package.json` is refreshed from it (as `make package.json` does), and the highlighting check now fails if the language or grammar contribution is missing.
18. **Syntax highlighting.**
    - `vsce/syntaxes/verum.tmLanguage.json` is a TextMate grammar contributed for the `verum` language.
      Reserved words are always keywords; contextual words (the g4 `ident` rule) are keywords only in keyword positions: steps (`at`, `each`, `call`, `delete`, `on`) at the start of a statement, declarations (`view`, `events`, `setOptions`) at the start of a line, clause words (`as`, `to`, `checking`, `paying`, `within`, `invariant`, `while`, `when`) unless followed by `:`, `=`, `,`, `.`, a closing bracket, an operator or `(`, or preceded by `.`, an operator, an opening bracket, a comma or a word that expects an expression or a name, and `then` and `checking` before `{` or alone on a line.
    - `vsce/scripts/check-verum-highlighting.js` (in `scripts/check-verum-editor-parser.sh`) reads the keywords from `Verum.g4`: every reserved word must be highlighted, and every contextual word needs a keyword sample in the script, so a word added to the grammar fails the check until it is highlighted.
      On the corpus and on a synthetic source per contextual word (the word as a parameter, binding, record key, field, argument, operand, view field and clause operand), the editor parser is the oracle: a contextual word is highlighted as a keyword exactly when the parser does not read it under `ident`.
      It also checks names (capitalized ones as types, ones before `(` as functions), operators, strings, numbers and comments.
      The corpus alone has 2 contextual words used as names; the synthetic sources add 490.
    - A regex cannot tell a clause word used as a name from a keyword next to another clause word (`paying within within else`); those tokens (2 in the corpus, 108 in the synthetic sources) are counted and not checked, and the guide says so, as it does for lowercase constructors named like a clause word.
      `view`, `events` and `setOptions` are highlighted only at the start of a line.
    - Mutating the highlighting grammar (dropping a keyword, a look-behind, the step-position rule, a declaration rule) makes the check fail; the oracle found `each` after `{` on one line and `to (...)` read as a call in the corpus, and `transfer to to A` and `if then { ... }` in the synthetic sources.
    - After an independent review: a contextual name after an operator, an opening bracket, a comma, `else`, `publishes` or `pays` (`i <= to while`, `n == to {`, `publishes to {`) was highlighted as a keyword, and `then` or `checking` alone on a line before a `{` on the next was not; both are fixed and in the synthetic sources.
      The corpus check did not cover comments, names or operators (removing those rules passed); it does now, and removing any top-level rule of the grammar fails it.
      The lockfile keeps `nanoid` at 3.3.4.
    - New development dependencies of `vsce/`: `vscode-textmate` and `vscode-oniguruma`, which VS Code itself uses to tokenize, for the check only.
19. **Grammar and compiler agreement.**
    - Where they disagreed, the stricter or safer reading was taken.
      The compiler now follows `Verum.g4` in:
      - a protocol's declarations, separated from each other and from the first step by a newline or `;`;
      - ASCII names (a look-alike letter from another script could hide a different name);
      - only spaces and tabs between tokens (a no-break space or form feed is invisible), and a carriage return only before a newline;
      - no carriage return in a string;
      - no carriage return without a newline, U+2028, U+2029 or bidirectional control (U+202A–U+202E, U+2066–U+2069, U+061C) in a comment or a string: an editor shows them as a line break or a reordering, so `// check⏎assert(false)` with a lone carriage return looked like an `assert` while being part of the comment, and verified (found by the review; the grammar's comment had gone to `~[\n]*` in this change, which made the editor accept it too);
      - a version of numbers separated by dots after `verum`, with spaces or tabs before it;
      - `_` only as a pattern or a parameter (`fn(_) => 0`), never as a name;
      - `at`, `call` and `delete` starting a step only before a name, and `each` only before `[`, with a name or list followed by members, calls and indexes as the operand (otherwise the word is a name, as the grammar reads it).
    - `Verum.g4` now follows the compiler in:
      - numbers (no leading `0`, `_` only between digits, digits after `0x`; a `BADNUMBER` token catches any other digit-led run);
      - `delete` taking an indexed target, without a constructor record in it;
      - a declaration right before a protocol's `}`;
      - empty record patterns and variants (`Dot {}`);
    - `refuse` and `checkName` kept an empty source name in the error position, so a refusal lost to any parse error at the same line and column; that is why some refusals had moved into the lowering.
      They now keep the file's name, which no existing golden changed, and `delete m` gets its own message instead of a list of expected tokens.
    - `scripts/check-verum-grammar.py` read files in text mode, which turns a lone carriage return into a newline; it reads them unchanged now.
    - A differential fuzz compared the compiler's parser (lexer and parser only) with the editor parser on 21,000 mutants of the corpus (line joins, token deletions and duplications, inserted characters, names replaced by keywords).
      Before: dozens of disagreements, in both directions. After: the editor never rejects what the compiler accepts, and every program it accepts that the compiler refuses is refused by a rule checked after the syntax: a reserved word or clause keyword used as a name, an argument to a type that takes none, `Name { ... }` with `Name` not a declared constructor (35 cases, each with a name right before the `{`), or `setOptions` outside a protocol's declarations (found by the review).
      `Verum.g4`'s header documents the constructor rule.
    - New tests: `verum_lexical` and `verum_grammar_agreement` (positive), and 16 syntax negatives, listed for the grammar checks.
