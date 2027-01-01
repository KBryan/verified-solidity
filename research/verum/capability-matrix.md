# Capability matrix

Status on 2026-12-22.
"Tested" means that a test in this repository fails if the feature breaks.

- **Tested**: positive and negative tests.
- **Thin**: works, with few tests or no negative ones.
- **Partial**: works in some cases.
- **Proposed**: described in [proposals](proposals/README.md); not in the language.
- **Unsupported**: not available, and not planned here.

## Language

| Feature | Status | Evidence |
|---|---|---|
| Functions, immutable values, no shadowing or recursion | Tested | `hs/t/y/verum_core`, `hs/t/n/verum_*`, level 02 |
| Records, data types, exhaustive `match`, nested and literal patterns, guards | Tested | `hs/t/y/verum_patterns`, `verum_lit_patterns`, level 04 |
| Refinement types on values | Tested | `hs/t/y/verum_refine`, `hs/t/n/verum_refine_*`, level 03 |
| Refinement types in interfaces, function types and payloads | Unsupported | refused, because Reach would assume them |
| `publishes`, `pays`, `checking`, `transfer` | Tested | `hs/t/y/verum_protocol`, levels 05 to 09 |
| `within`, with `closeTo` or a block of steps | Tested | `verum_reduce_timeout`, levels 05, 06, 08, 09 and 12 |
| `loop` and `reduce` with invariants | Tested | `verum_loop`, `verum_reduce`, levels 03, 07 and 09 to 13 |
| `fork` | Tested | `hs/t/y/verum_fork*` |
| `call` and `api` | Tested | levels 01 to 04 and 07 |
| `Map` | Tested | levels 04, 11 and 13 |
| Invariants over the sum of a `Map` | Tested | level 13, with an addition that stops at `UInt.max`. `Map.sum` itself cannot be proved |
| Views and events | Thin | levels 01, 07 and 13; a view cannot be set inside a `reduce` case |
| Exact names in the ABI, with `as` | Tested | [`erc1271-verum`](../../examples/erc1271-verum/README.md) in Foundry, and `hs/t/{y,n}/verum_exact_*`. Only the name is fixed: nothing checks what a standard says about the function |
| Commitments and `unknowable` | Tested | levels 05 and 06, `hs/t/{y,n}/verum_unknowable_*`, [probes](evidence/smartbugs/README.md#a-gap-in-unknowable) |
| Tokens other than the network token | Tested | level 13, on Ethereum, with five kinds of token. Tokens that take a fee or rebase are not supported |
| Calls to other contracts with `remote` | Tested | [`price-feed-verum`](../../examples/price-feed-verum/README.md), in Foundry. The answer is trusted. A call that sends ether, and `new Contract`, need an imported `.rsh` module |
| Reading precompiles and system contracts, and running opcodes that solc does not have, with `Contract.evmRead` | Tested | `evm_read_*` goldens, and [`evm-features-verum`](../../examples/evm-features-verum/README.md) on five hardforks in Foundry, not on a real network. Only reads; the answer is trusted |
| `Array.reduce`, `xs.reduce` and other members named by a keyword | Tested | `hs/t/y/verum_reference`; after `.` a keyword is a member name |
| Importing `.rsh` modules | Tested | `verum_helper`; Verum's refusals do not apply inside |

## Verification

| Capability | Status | Evidence |
|---|---|---|
| Arithmetic, balance and end-of-program claims | Tested | levels 02, 06 to 08, treasury |
| Refusing to compile with verification off | Tested | `reachc --diagnostics` specs |
| Undecided claims rejected | Tested | specs with a solver that answers `unknown` |
| Authorization stated with `assert` | Tested | level 10, treasury, [limits](evidence/limits) |
| Saying who may call an `api` (`by P`, `by anyone`, `by rule`) | Tested | required: [`anyone-can-withdraw.verum`](evidence/limits/anyone-can-withdraw.verum) is refused. `verum_api_*` goldens, and [`CallerRules.t.sol`](../../examples/verum/foundry-test/test/CallerRules.t.sol) calls each kind of step as each account |
| Noticing that the stated caller is the wrong one | Unsupported | [`anyone-can-withdraw-declared.verum`](evidence/limits/anyone-can-withdraw-declared.verum) says `by anyone`, and verifies. In the playground every function has a tested table of who may call it |
| Liveness: money can be withdrawn | Not proved; a warning finds some cases | [`never-pays-out.verum`](evidence/limits/never-pays-out.verum) verifies, with warning `RW0007`: [its rule and what it misses](../../specs/warn-stuck-funds.md). [Findings F4 to F6](evaluation/README.md#findings) are cases in the playground, found by tests |
| Refusing ether sent outside the program | Tested | when the contract runs, and not proved: `Balance.t.sol` for each level, [`stray-ether`](../../examples/stray-ether/README.md). Forced ether cannot be refused |
| Refusing re-entry during a step | Tested | when the contract runs, and not proved: [`token-safety`](../../examples/token-safety/README.md), for tokens, remote calls and `new Contract`; [`pay-wallets`](../../examples/pay-wallets/README.md) for payments in ether, and `Wallets.t.sol` for each level that makes one |
| Paying smart-contract wallets | Tested | the same tests. A recipient that refuses still stops the step |
| The bound on payments | Partial | assumed. `verify.json` lists it, for tokens in `vr_assumptions` and for ether in `vr_networkAssumptions`: [`payment-bound.verum`](evidence/limits/payment-bound.verum) |

## Tools

| Capability | Status | Evidence |
|---|---|---|
| Repeating a verification from its report (`--reproduce`) | Tested | every playground program on each pull request, and between Linux and macOS before a release: [what was measured](assurance/reproducibility.md) |
| Verified Solidity (`--sol`) | Tested | golden tests; behavioural tests and a comparison with hand-written contracts for 14 programs |
| Algorand TEAL | Thin | CI runs four small Verum programs on a private node: [loops](../../examples/algo-loop-values/README.md), [multiplication and division](../../examples/algo-mul-div/README.md), and shifts in [the contract](../../examples/algo-shifts/README.md) and [the frontend](../../examples/algo-shifts-js/README.md). Each was written for a mistake that was found. The playground is not run there, and the TEAL is not compared with the interpreter. Up to 0.1.18, a verified program could give a wrong contract: see [the changelog](../../docs/src/changelog/index.md) |
| JSON diagnostics | Tested | specs; every rejected variant's category |
| Diagnostics that name the source variable | Partial | network balance is `netBalance`; some computed values keep names such as `v1506` |
| Exact columns in Verum errors | Partial | only for syntax errors and refusals |
| Editor support | Tested | grammar and highlighting checks over the whole corpus |
| Comparison with a reference interpreter | Tested | all 16 programs, in CI: [differential testing](assurance/differential-testing.md) |
| Lowering straight into the evaluator | Proposed | the guide's roadmap |
