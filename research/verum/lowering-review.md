# Review of the Verum lowering

Status on 2026-12-24, for the compiler at commit `a50e678`, before the fixes listed under [Findings](#findings).
The question: is there a Verum program whose lowered Reach means something other than what its author wrote?
Such a bug would verify the wrong contract, and nothing later in the pipeline would notice.

This was a review by reading and by experiment.
It is not a proof, and it does not show that the lowering is correct.

## Method

- Read `Lexer.hs`, `Parser.hs`, `Syntax.hs` and `Lower.hs` in `hs/src/Reach/Verum/`, and compared them with the [language guide](../../docs/src/guide/verum/index.md).
- Wrote more than 150 small programs.
  Each states the documented meaning as an `assert` over published values, so Z3 checks it for every input, or makes a claim that must fail.
- Turned the probes that behaved correctly, and had no test, into 21 golden tests: `hs/t/y/verum_probe_*`, `hs/t/n/verum_probe_*` and the module that one of them imports.

## Coverage

"Test" is a test that would fail if the lowering of that form were wrong, judged by reading the tests rather than by mutating the compiler.
Golden tests are named without `verum_`; `Test_Verum` is `hs/test/Reach/Test_Verum.hs`.

### Module items and declarations

| Constructor | Meaning | Lowered to | Test |
|---|---|---|---|
| `IImportList` | import names | `import { x } from` | `lib` |
| `IImportAs` | import a module under a name | `import * as M from` | `probe_forms` (had none) |
| `ILet` | bind once, no shadowing | `const p = e;` | `core`, `shadow` |
| `IFn` | function, checked types, no recursion | `const f = (x$arg) => { const x = is(x$arg, T); ... }` | `core`, `annot_wrong`, `recursion` |
| `IType` | alias, or data type with its constructors | `const T = ...`, `Data({...})` and one `const` for each constructor | `adt`, `ctor_dup` |
| `IInterface` | record of types | `const I = {...}` | `probe_forms` (accepted), `refine_fun` (refused) |
| `IProtocol` | the application | `Reach.App`, with `verifyArithmetic: true`, `init` and `exit` | `Test_Verum`, `overflow` |
| `DParticipant`, `DApi`, `DView`, `DEvents` | actors, views, events | `Participant`, `API`, `View`, `Events` | `protocol`, `views_events`, `view_refined`, `events_refined` |
| `DOptions` | compiler options | `setOptions(...)` after the fixed one | `setoptions_arith`, `probe_options_twice` |
| `FInclude` | include a record of fields | `...e` | `reference`, `probe_refined_include` |

### Steps and consensus

| Constructor | Meaning | Lowered to | Test |
|---|---|---|---|
| `IPublish`, `IPays` | one participant acts, then its block commits | `P.publish(...)` or `P.pay(e)`, with `.check`, `.pay`, `.timeout`; `commit()` at the brace | `probe_clauses`, `probe_unchecked`, `probe_unpaid` |
| `ICall` | anyone calls an API function | `const [[ps], k] = call(f)` with `.check` and `.pay` | `probe_clauses`, `probe_call_no_reply`, `call_within` |
| `IFork`, `Handler`, `HCase` | the first case to act wins, then all rejoin | `fork().api_(...)`, `.case(...)`, `; commit()` | `fork*`, `probe_clauses`, `probe_when_only`, `Test_Verum` |
| `then` blocks | steps after a case, which end the program | `commit()`, the steps, `exit()` | `fork_then`, `fork_all_end`, `Test_Verum` |
| `IReduce`, `ReduceTimeout` | race in a loop | `parallelReduce`, `.invariant`, `.while`, `.timeout` | `reduce*`, `Test_Verum` |
| `ILoop`, `INext` | loop with explicit state | `var`, `invariant`, `while`, `[s] = e; continue;` | `loop`, `probe_next`, `probe_second_invariant`, `probe_next_arity` |
| `c_within`, `Else` | time limit | `.timeout(t, () => ...)`, ending in `exit()` | `timeout_block*` |
| `IAt`, `IEach` | local steps | `P.only`, `each` | `protocol`, `member_step` |
| `ITransfer` | pay out | `transfer(e).to(a)` | `probe_effects` |
| `IMapSet`, `IMapDel` | map entries | `m[k] = v`, `delete m[k]` | `core`, `delete_record` |
| `IViewSet` | set a view's field | `V.f.set(e)` | `views_events`, `view_*` |
| `IIf`, `IExpr` | statement, or the value of a block when last | `if`, or `return` | `core`, `Test_Verum` |

### Expressions, patterns and types

| Constructor | Meaning | Lowered to | Test |
|---|---|---|---|
| `EBin`, `ENot` | documented precedence; `and` and `or` stop early | fully parenthesized | `probe_operators`, `probe_or_and`, `probe_not_and`, `probe_effects` |
| `EBin "=="`, `"!="` | same type on both sides | `((p$, q$) => p$ == is(q$, typeOf(p$)))(a, b)` | `eq_types`, `eq_bool_number`, `probe_effects` (each side once) |
| `EPipe` | `x \|> f(a)` is `f(x, a)` | the call | `probe_operators`, `probe_effects` |
| `EIf` | a value; one branch runs | `(c ? a : b)` | `probe_effects`, `Test_Verum` |
| `EMatch`, `Arm`, `MPat`, `MPay`, `Lit` | the first arm that matches | `.match`, or arm functions and a dispatch | `patterns`, `lit_patterns`, `probe_match`, `match_*`, `twice_pattern` |
| `ECall`, `ELam`, `Body` | call and function | the same; `reveal` becomes `declassify` | `core`, `probe_operators`, `reveal_redef` |
| `ASpread`, `RSpread`, `RKV`, `RShort` | spread and record fields, in order | the same | `probe_forms` (arguments had none), `probe_operators` |
| `ETuple`, `EArr`, `ERec`, `ECtorRec`, `EDot`, `EIndex` | data | the same | `core`, `adt`, `reference` |
| `ENum`, `EStr`, `EBool`, `EUnit`, `EName` | literals and names | the same | `lexical`, `probe_operators`, `strings`, `string_escape` |
| `TRefine` | a condition to prove | `Refine(T, p)`, only under `is` | `refine*`, `probe_refined_nested`, `refine_array`, `refine_map` |
| `TName`, `TFun`, `TRec`, `TTuple`, `TUnit`, `TArg` | types | `Fun`, `Object`, `Tuple`, `Null` | `reference`, `annot_wrong` |
| `PName`, `PWild`, `PTuple`, `PRec` | destructuring | the same | `core`, `reference`, `probe_operators` |

## What was attacked, and what happened

- **Name capture.** A name may not contain `$`, so no program can name `x$arg`, `m$0` or `p$`.
  The names that the lowering itself writes (`is`, `typeOf`, `declassify`, `Data`, `Object`, `commit` and others) cannot be rebound: Verum refuses some, and Reach refuses the rest with `RE0056`.
- **Order and number of effects.** Transfers inside tuples, arguments, operands, pipes, comparisons, `and`, `or`, `if` and `match` happened once, from left to right, and only in the branch taken.
- **Precedence.** The documented grouping was proved for every value, and the other grouping was refused.
- **Clauses.** With a clause present, its claim was proved; with it removed, the claim failed.
  This holds for `publishes`, `pays`, `call`, and both kinds of `fork` case.
  `when` is not a check, as documented.
- **Loops.** `next (j, i)` swaps, a second `invariant` counts, and a state of the wrong length is refused.
- **Options.** No form that was tried switches the arithmetic proofs off.
- **Imports.** A refinement in an imported interface is assumed of an honest participant only.
  A claim that relies on it after publication fails.

### The binding order of `call`

`ICall` binds the call's parameters after it lowers the clauses, while a `reduce` or `fork` case binds them first.
So the lowering lets a `checking` block of a `call` rebind a parameter, where it refuses the same in a case.
Reach then refuses the program with `RE0056`, for an ordinary name.
The names that Reach treats specially do not get through either: `_x` fails with `RE0068` and `this` with `RE0018`.
No program was found whose meaning changes.
The cost is a less clear error: see `probe_call_shadow` beside `probe_case_shadow`.

## Findings

In none of these did a false `assert` verify.
The first three were fixed on 2026-12-24 by refusing the program.

1. **A repeated field in a pattern lost a test (medium, fixed).**
   `Two { a: 1, a: 2 } => ...` verified, and the contract tested only `a == 1`; Foundry confirmed it.
   The dispatch looked fields up by name and kept the first.
   Records, record types and lists of fields also accepted a repeated name, and kept one.
   Tests: `twice_pattern`, `twice_record`, `twice_api`.
2. **An escape in a string kept its backslash (medium, fixed).**
   The lowering wrote `\"` as a JavaScript escape, which Reach does not decode.
   So `digest("a\"b")` hashed four bytes, and could not match a digest of the three-byte string.
   Tests: `string_escape`, `strings`.
3. **A refinement in the type of an array or a map was ignored (low to medium, fixed).**
   `array(Positive, [0])` verified, although the guarantees guide says that refinements are proved.
   Twenty attempts to make the verifier rely on such a refinement failed.
   Tests: `refine_array`, `refine_map`, `refine_value`, `refine_proved`.
4. **A less clear error for a shadowed `call` parameter (low, open)**, as above.
   Binding the parameters before the clauses would fix it.

## Not examined

- Reach's own evaluation, optimization and code generation, beyond what the probes ran.
- Behaviour of the TEAL output: the golden tests compile for ALGO, but nothing was run on Algorand.
- Whether each test fails under a deliberately broken lowering. No mutation testing was done.
- Layout and lexing beyond the existing `layout*`, `lexical` and `grammar_agreement` tests. Agreement between the grammar and the parser rests on `scripts/check-verum-grammar.sh`, which CI runs.
- Remote contract calls, tokens, and Verum imported from `.rsh`.
- Very large programs, and combinations of nested loops with `fork` and `then`.
