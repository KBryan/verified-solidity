# Feature: use EVM features that the pinned solc does not have

Status on 2026-12-25: **approved**, with all five [decisions](#decisions). Tickets 1 and 2, the `address` and `code` forms, ticket 3, the example, and ticket 4, the guides, are implemented and wait for review. It changes the verifier, the Solidity backend and the code that contracts deploy, so each ticket still needs human review.

## Feature Description

Ethereum adds features faster than this compiler can adopt them.
Emitted Solidity targets solc 0.8.26 with `evmVersion: paris`, so a Verum program cannot use an opcode such as `BLOBHASH` or `CLZ`, and has no good way to call a precompile such as P-256 signature verification.

This feature adds one primitive, `Contract.evmRead`.
The program declares what it reads, in one of two forms:

```verum
// CLZ (EIP-7939): an opcode, as a few bytes of EVM code
let clz = Contract.evmRead({
  code: "0x6000351e60005260206000f3",
  takes: [UInt], gives: UInt,
  example: [[1], 255]
})

// P256VERIFY (EIP-7951): a precompile, by its address
let p256 = Contract.evmRead({
  address: 0x100,
  takes: [Bytes(32), UInt, UInt, UInt, UInt], gives: Maybe(UInt),
  example: [[hash0, r0, s0, x0, y0], Maybe(UInt).Some(1)]
})
```

It then uses it as a function, in a step:

```verum
let zeros = clz(x)
check(zeros <= 256, "clz")          // the verifier knows nothing about the answer until this
match p256(h, r, s, x, y) {
  Some(ok) => ...
  None => ...                       // the precompile returned nothing: not a valid signature
}
```

(The syntax is proposed. Today's Verum already parses and verifies records with these fields, so the grammar does not change.)

What makes it safe to offer:

- **The EVM enforces that it only reads.** The call is a `STATICCALL` to separate code, which cannot change storage, send ETH, emit events or create contracts, whatever its bytes are.
- **The verifier assumes nothing about the answer.** A wrong declaration can make a program refuse to verify or do the wrong thing. It cannot make a false claim provable.
- **The contract refuses to deploy where the feature is missing**, because the constructor runs the example.

## User Story

As a developer who writes contracts in Verum
I want to use an EVM opcode, precompile or system contract that solc 0.8.26 does not offer
So that I need neither wait for a compiler upgrade nor give up the proofs about the rest of my contract

## Problem Statement

Everything here was observed on 2026-12-25, with `reachc` 0.1.14 and the solc 0.8.26 pinned in `DEPS`.

**Which features solc 0.8.26 has, in inline assembly:**

| | `paris` (what we emit) | `cancun` (its newest) |
|---|---|---|
| `basefee`, `prevrandao` | yes | yes |
| `blobhash`, `blobbasefee`, `tload` | refused | yes |
| `clz` | not found | **not found** |
| `verbatim`, which emits any bytes | not found | **not found** |

So a newer `evmVersion` helps with some opcodes, and never with those that came after the pinned solc.

**What a Verum program can do today:**

| Way | Why it is not enough |
|---|---|
| `Contract.rawCall(target)(data, gas)` | It is a `CALL`, so the target may send ETH back. The verifier must allow for that: a contract that only makes one such call fails to prove `invariant balance() == 0`. It also returns `BytesDyn`, hides failure in a flag, and needs the target from a participant, because `Address(256)` is `RE0035` |
| `remote(target, I)` | It sends a function selector first, which precompiles and system contracts do not expect |
| A companion contract, with `ContractCode` | Its Solidity has the same solc and the same `paris`. A `.bin` file is accepted, but is also reached by a `CALL` with a selector |

## Solution Statement

### One mechanism for all three kinds

| Kind | Form | Examples |
|---|---|---|
| Opcode | `code` | `CLZ`, `BLOBHASH`, `BLOBBASEFEE`, later ones that push a value |
| Precompile | `address` | P-256 (`0x100`), KZG (`0x0a`), BLS12-381 (`0x0b` to `0x11`), `modexp` (`0x05`) |
| System contract | `address` | beacon roots (EIP-4788), block hashes (EIP-2935) |

- With `address`, the contract does a `STATICCALL` to that address.
- With `code`, the constructor first deploys the bytes as a small contract of its own, the *helper*, and keeps its address in an `immutable`. The contract then does a `STATICCALL` to the helper.

The emitted `.sol` stays self-contained and still compiles for `paris`: to solc, the new opcode is only data.

### What was tried

A Solidity prototype of the emitted code, compiled by solc 0.8.26 for `paris` and run on Anvil:

| Contract | `osaka` | `cancun` | `paris` |
|---|---|---|---|
| `CLZ` helper; example `1` gives `255` | deploys; `clz(0)` = 256, `clz(255)` = 248, `clz(max)` = 0 | does not deploy | does not deploy |
| `BLOBHASH` helper; example has no expected answer | deploys | deploys | does not deploy |
| P-256 at `0x100`; example is a real signature | deploys; the signature gives `Some(1)`, and an altered one `None` | does not deploy | does not deploy |

Deploying the contract with the `CLZ` helper took 197,998 gas in total. A transaction that reads it and stores the answer took 46,714.

Helpers that misbehave, on `osaka`, called through the prototype:

| Helper | Result |
|---|---|
| `SSTORE`, `TSTORE`, `LOG0`, `SELFDESTRUCT`, `CREATE`, `INVALID` | the read reverts |
| Returns 1 byte, 64 bytes, or 1 MB instead of 32 bytes | the read reverts, and the 1 MB is not copied |
| Calls back a function of the contract that writes its state | that inner call fails; the state is unchanged |

**One attack worked.** `STATICCALL` binds our contract, but anyone can call the helper directly with an ordinary `CALL`.
A helper that answers 1, and contains `SELFDESTRUCT` on another path, was destroyed by a stranger:

| | `paris` | `osaka` |
|---|---|---|
| A stranger calls the helper later | destroyed: the read now silently gives `None` | survives (EIP-6780) |
| A factory deploys the contract and calls the helper in the same transaction | destroyed | **destroyed** |

So the compiler must also read the bytes, and refuse the opcodes that make this possible.

### Rules for an answer

| The call | `gives: T` | `gives: Maybe(T)` |
|---|---|---|
| succeeds, with exactly the size of `T` | the value | `Some(value)` |
| succeeds, with nothing | revert | `None` |
| succeeds, with any other size | revert | revert |
| fails, for any reason | revert | revert |

A failure always reverts, and is never a value that the program can act on.
Otherwise a caller could supply just too little gas, make the call fail, and choose the branch.
For the same reason there is no `gas` option: the call gets all the gas there is, and running out reverts everything.
This covers the call itself, and not calls that the code at the address makes: if one of those runs out of gas and the code hides it, the read succeeds with whatever the code answers.
The compiler cannot see that, so the documentation warns of it. Precompiles make no calls.

`Maybe` exists because P256VERIFY says "invalid" by returning nothing.
An address without code also returns nothing, so **with `Maybe` the example must be one that gives `Some`**. That is how the constructor tells the two apart.

### Types

| | Allowed | Encoding |
|---|---|---|
| `takes` | `UInt`, `Digest`, `Bytes(n)`, `Array(Bytes(32), m)` | the exact bytes one after another, as `sha256` does today |
| `gives` | `UInt`, `Digest`, `Bytes(n)` with `n` a positive multiple of 32, or `Maybe` of one | the exact bytes |

There is no selector, length or padding, because precompiles take none.
Every size is known when the program compiles.
No program can write a `Digest` that is known when compiling, so in an `example` it is written as its 32 bytes.
Types with values that the bytes could violate, such as `Bool`, are left out: `gives: UInt` and `check(v <= 1)` says the same and is checked.
A type with a refinement is refused, because Reach would assume it.

### What the author still has to get right

The proofs hold for any answer, so they do not say that the answer means what the author thinks.
`example` tests one case at deployment, and with a value of [the block that deploys](verum-evm-read-deploy-block.md) that is another case in each deployment. The documentation must say plainly that:

- the bytes in `code`, and the choice of `address`, are trusted, and appear in `vr_assumptions`;
- on another chain, an opcode may exist and mean something else, or an address may hold another contract;
- `BLOBHASH`, `PREVRANDAO` and the like are chosen or influenced by whoever sends the transaction or builds the block.

### Not covered

| Feature | Why |
|---|---|
| `TLOAD`, `TSTORE` | They act on the storage of the contract that runs them, so a helper would only see its own. Their main use, a re-entry lock, is the compiler's to generate |
| `CREATE2`, `SELFDESTRUCT`, `DELEGATECALL`, sending ETH | They change state or move money, which the verifier has to model. Each needs a primitive of its own |
| `MCOPY`, `PUSH0` | They only save gas. They belong to a decision about `evmVersion` |
| System contracts that take requests (EIP-7002, EIP-7251) | They need a payment and change state. `Contract.rawCall` can do it |
| Inputs or answers whose size is not known in advance | No use for it yet |
| Opcodes about the frame itself, such as `ADDRESS` or `CALLER` | In a helper they describe the helper. Solidity has them already |

## Relevant Files

Use these files to implement the feature:

- `hs/src/Reach/Eval/Core.hs`: `SLPrim_Contract_rawCall` (from line 4756) and `hashBytes` (from 2546) are the models for the primitive and for its arguments. `doInteractiveCall` at `SLPrim_remotef` shows how an answer reaches the participants through `doInternalLog`.
- `hs/src/Reach/Eval/Error.hs`: new error `RE0146`; 145 is the last one used on `main`. Check again when starting.
- `hs/src/Reach/AST/SL.hs`, `hs/src/Reach/EditorInfo.hs`: the new primitive.
- `hs/src/Reach/AST/DLBase.hs`: the new expression `DLE_EvmRead`. `isPure`, `isLocal` and `canDupe` are all `False`.
- `hs/src/Reach/{AnalyzeVars,CollectCounts,CollectTypes,EPP,Freshen,Optimize,Pandemic,Sanitize,StuckFunds,Subst}.hs`, `hs/src/Reach/AST/DL.hs`, `hs/src/Reach/Backend/JS.hs`, `hs/src/Reach/Simulator/Core.hs`: one case each, next to `DLE_Remote`. In `EPP.hs` it needs `recordOutputVar`, as `DLE_Remote` does.
- `hs/src/Reach/Verify/SMT.hs` (line 1556): the answer is `unbound`, and `recordBoundary` reports it. `hs/src/Reach/Verify/Knowledge.hs`: as `DLE_Remote`.
- `hs/src/Reach/Connector/ETH_Solidity.hs`: `solHashBytes` packs the arguments; `solSilentCall` locks the views; `solRequireMsg` numbers the errors; `state_defn` in `solProg` is where the `immutable`s go.
- `hs/src/Reach/Connector/ALGO.hs`: refuse it, as `Err_RawCallUnsupported` does: new error `RA0004`.
- `hs/src/Reach/Connector/ETH_solc.hs`: read only. The `paris` pin stays.
- `hs/src/Reach/VerifyReport.hs`: the comment on `BoundaryAssumption` lists the kinds.
- `hs/src/Reach/Verum/`, `hs/grammar/`: no change expected. `Contract.rawCall` already passes through the lowering.
- `hs/app/verum-interp/`: no change expected; it must stop with exit code 3, "unsupported".
- `examples/sha256-rawcall/`: the model for an example with Foundry tests. `.github/workflows/ci.yml` lists the examples (from line 137).
- Docs: `docs/src/rsh/consensus/index.md` (after `Contract.rawCall`), `docs/src/rsh/errors/index.md`, `docs/src/changelog/index.md`, and the `verum`, `verum-guarantees`, `verified-solidity-interop` and `verified-solidity-start` guides. The last one says that newer opcodes "are rejected".
- `research/verum/capability-matrix.md`.

### New Files

- `hs/src/Reach/EvmCode.hs`: reads the bytes of `code`, and says which opcodes are refused or unknown.
- `hs/test/Reach/Test_EvmCode.hs`: its tests.
- `hs/t/y/evm_read_*` and `hs/t/n/evm_read_*`: the goldens listed under [Testing Strategy](#testing-strategy).
- `examples/evm-features-verum/`: `index.verum`, `rejected-*.verum`, `README.md` and `foundry-test/`.

## Contract

**Risk**: R3 — a mistake could prove a false claim, or let a stranger change what a deployed contract that holds money reads.
The repository rates `hs/src/Reach/Verify/`, `hs/src/Reach/Connector/` and `hs/sol/` High, and requires human review for the first two.
Someone who did not write it must review `Verify/`, `Connector/` and `EvmCode.hs`, and try to break them.

**Threat model**:

| Who | Can do | Must not be able to |
|---|---|---|
| Any account | call the contract with any arguments and gas; call the helper directly; deploy the contract from a factory and act in the same transaction | change what a read answers, or choose a branch by making a read fail (except where the code at the address hides that a call of its own failed) |
| The code at `address` | return anything; use all the gas; call back | change the contract's state or balance, or be believed without a `check` |
| The author, by mistake | give wrong bytes, a wrong address or wrong types | get a false claim proved, or a contract that deploys although its example fails |
| Whoever deploys to the wrong chain | — | get a working contract where the feature is missing |

**Invariants**:

1. The verifier learns nothing from an answer except its type. Two reads with the same arguments may differ.
2. A read is always a `STATICCALL`. It never carries ETH, and never opens `receive`.
3. A read never continues after a failed call or an answer of the wrong size. The only answer without data is `None`, and only where the program wrote `Maybe`.
4. A deployed contract has run every example successfully, in its constructor.
5. No account can remove or change a helper after it is deployed, if the compiler knows all of its opcodes.
6. Every read is in `vr_assumptions`, with its address or the digest of its bytes.
7. The bytes that the example sends and those that a step sends come from the same encoder.
8. A program without `evmRead` gives the same `.sol`, ABI and error table, byte for byte.
9. The compiler never moves a read out of its branch, merges two, or drops one that the program makes. Array reads have been [moved out of a branch](verifier-branch-soundness.md) before.

**Refusals**, all before anything is emitted:

| Program | Error |
|---|---|
| Both `address` and `code`, neither, a field missing, or an unknown one | `RE0146` |
| `code` that is not hex, is empty, starts with `EF` (EIP-3541), or is over 24,576 bytes (EIP-170) | `RE0146` |
| `code` with `SELFDESTRUCT`, `CALLCODE`, `DELEGATECALL`: a stranger could remove the helper | `RE0146`, with the offset |
| `code` with `CALL`, `STATICCALL`, `CREATE`, `CREATE2`, `LOG0` to `LOG4`: a helper only computes | the same |
| `code` with `SLOAD`, `SSTORE`, `TLOAD`, `TSTORE`: this is the helper's storage, not the contract's | the same |
| `code` with `GAS`, `BALANCE` or `SELFBALANCE`: the caller, or anyone who sends ETH to the helper or another account, could choose the answer. Added after the review of ticket 2, which did it with `GAS` and `SELFBALANCE`; `BALANCE` was added later, because `ADDRESS BALANCE` is `SELFBALANCE` | the same |
| An `address` or `code` that is not known when compiling, or an address of 0 or over 160 bits | `RE0146` |
| An `example` with a value that is not known when compiling, except [those of the block that deploys](verum-evm-read-deploy-block.md) | `RE0146` |
| A type outside the [table](#types), or with a refinement, also behind an alias | `RE0146` |
| No `example`, one of the wrong types, or one that expects `None` | `RE0146` |
| `Maybe` without an expected answer in the example | `RE0146` |
| A read outside a consensus step, such as in `at P`, a view, or `checking`, which the caller also runs | the existing error for the mode |
| A program for Algorand | `RA0004` |

When it runs, a contract refuses the cases in [Rules for an answer](#rules-for-an-answer), each with its own number in `errors.json`.

**An opcode that the compiler does not know** is allowed, because that is the purpose.
It also lets a program use an experimental version of Ethereum, before any solc or `reachc` supports it.
It is named in `vr_assumptions`, because the compiler cannot say two things about it:

- that a stranger is unable to misuse it, by calling the helper directly;
- that the rest of the bytes were read correctly. If the opcode has data after it, as `PUSH1` does, the compiler takes that data for opcodes. A data byte such as `7f` (`PUSH32`) would make it skip the next 32 bytes, and miss a refused opcode in them.

So after an unknown opcode the check of the later bytes is a help and not a guarantee, and invariant 5 then rests on the author. The report says so in these words.

**Failure behaviour**: a read either gives an answer of the right size or reverts the whole transaction, so there is no state in between.
If creating a helper or running an example fails, the deployment reverts and no contract exists.
A chain that later removed a precompile would make a read with `gives: T` revert, and one with `Maybe(T)` give `None`; no known chain has done so, and the guide will mention it.

**Smallest counterexample to prevent**:

```text
helper = "answer 1, but SELFDESTRUCT if called with data"
-> a factory deploys the contract and calls the helper with 1 byte, in one transaction
-> the example passed, but the helper has no code
-> every read succeeds with no data -> `None` -> the program takes its "invalid" branch and refunds
```

The check of the opcodes stops this. It was reproduced on `paris` and `osaka`.

**Simpler alternative rejected**:

| Alternative | Why not |
|---|---|
| Set `evmVersion: cancun` | It gives nothing after Cancun: solc 0.8.26 has no `clz`. Every contract would then need a newer chain. As an option for `MCOPY` and `PUSH0` it is a separate decision |
| Upgrade solc | It moves the same limit a little further, for every user, and changes all emitted bytecode |
| Use `Contract.rawCall` | Observed above: `balance() == 0` cannot be proved after it |
| Inline assembly in Verum | It runs in the contract itself, so it can write any storage or send any ETH. No proof about the contract would hold. The pinned solc still refuses new opcodes |
| Only a fixed list of features built into the compiler | Safer for each entry, but the next feature would again wait for a release. The example program has reviewed declarations to copy instead |
| New Verum syntax | It would change the grammar, two parsers, the highlighting and the formatter, and add no safety |

## Implementation Plan

### Phase 1: Foundation

The primitive, the expression `DLE_EvmRead`, and what the verifier does with it, for the `address` form.
This phase decides soundness, so its false claims are tested before the backend exists.

### Phase 2: Core Implementation

The Solidity for `address`; then `EvmCode.hs` and the helpers for `code`.

### Phase 3: Integration

The refusal on Algorand, the example in Verum with tests on several hardforks, CI, and the documentation.

## Step by Step Tasks

IMPORTANT: Execute every step in order, top to bottom.

### 1. Record the baseline

- Start from an up-to-date `main`. #140 and #142 are open and may take error numbers or change goldens.
- Run `scripts/check-goldens.py`, and keep the digest of every `.sol` that the examples emit, for invariant 8.

### 2. Add the primitive and the expression, for `address`

- Add `SLPrim_Contract_evmRead`, which checks the declaration, and a second primitive that it returns, which is the function. The declaration is allowed outside a protocol; the read only in a consensus step.
- Make all refusals in the evaluator, so that they hold for `.rsh` and `.verum` alike. Look for refinements in the source type, before `st2dte` removes them.
- Add `DLE_EvmRead`, with the target, the arguments, the type and the example. Do not reuse `DLE_Remote`, which has payments, bills and balance updates that must not apply.
- Add its case to each module listed above. Never use a wildcard to silence the compiler.
- Send the answer to participants through `doInternalLog`, as for remote calls.
- In the JavaScript backend and the simulator, do what `DLE_Remote` does; where that would need a made-up answer, stop with a clear message.
- Add `RE0146`, with its documentation, and goldens for each refusal.

### 3. Teach the verifier, and try to prove false claims

- `unbound` for the answer, and `recordBoundary` with kind `evmRead`, the address, and `havoc: <type>`.
- Add programs that must **not** verify: that an answer is the example's; that it is below a bound; that two equal reads agree; that a `Maybe` is `Some`. Also one of each inside a branch.
- Add programs that must verify: `invariant balance() == 0` with a read in the loop; a claim that follows from a `check` on the answer.

### 4. Emit Solidity for `address`

- Emit an `evmRead` function and its error numbers only into contracts that use it. Do not add it to `hs/sol/stdlib_reach.sol`, which is copied into every contract, or to `stdlibReverts`, which would renumber every contract's errors.
- Allocate the output buffer with the exact size, and compare `returndatasize()` before using it. Never copy more.
- Encode arguments with the function that `solHashBytes` uses.
- Store the target in an `immutable`, whose initial value is a call that runs the example. This needs no change to the constructor.
- Call `solSilentCall`, so that the code at the address cannot read this contract's views in the middle of a step.
- Refuse the program in `ALGO.hs` with `RA0004`, with documentation and a golden.

### 5. Add `EvmCode.hs` and its tests

- Read the bytes in order, and skip the data after `PUSH1` to `PUSH32`. The EVM finds valid jump targets the same way, so nothing can hide in that data.
- EIP-8024 adds opcodes with data after them. Confirm that their encoding cannot make this reading skip a refused opcode, and write down the reason in the module.
- Return each refused opcode with its offset, and the opcodes that are not in the table, with their offsets. Bytes after an unknown opcode are still checked, but reported as not certain.
- Do not try to tell whether refused bytes can be reached: refuse them anyway.

### 6. Emit helpers for `code`

- Deploy with a fixed 12-byte prefix, `61 <length> 80 600c 6000 39 6000 f3`, followed by the bytes. It has no `PUSH0`, so it runs on `paris`.
- Refuse a zero address after `create`, then run the example against the helper.
- Give one helper to each distinct declaration, however often it is used.
- In `vr_assumptions`, name the SHA-256 of the bytes and any opcode that the compiler does not know.
- Check that the size limits for deployment still report clearly when helpers make a contract too big.

### 7. Write the example in Verum, and test it on several hardforks

- `examples/evm-features-verum/index.verum`: `CLZ`, `BLOBHASH`, P-256, and beacon roots, each with a comment that names its EIP and explains its bytes.
  Changed when implementing: beacon roots are in `beacon-root.verum`. An `example` is fixed when compiling, and the contract of EIP-4788 forgets a timestamp after 8191 slots, so with it `index.verum` could be deployed for about 27 hours only. Since [verum-evm-read-deploy-block.md](verum-evm-read-deploy-block.md) that reason is gone, and the program stays on its own.
- `rejected-trusts-the-answer.verum`: claims a property of an answer without a `check`, and does not verify.
- Foundry tests that compile for `paris` and switch the chain with `vm.setEvmVersion`. This was tried and works.
- Repeat the attacks in [What was tried](#what-was-tried) against emitted contracts.
- Compare P-256 with test vectors from its EIP, and `CLZ` with a plain loop, on random values.
- Add the example to the list in `ci.yml`.

### 8. Document it

- The reference, the guides and the capability matrix listed above, and a changelog entry.
- Correct the sentence in `verified-solidity-start` that such opcodes are rejected.
  It had already been corrected for companions; what was missing is that the program itself can use them.
- In `verum-guarantees`, say what is proved, what the example tests, and what stays trusted.
- Say that a forged signature needs `enforce` or a `match`, because an honest caller cannot be promised that it passes.

### 9. Run the Validation Commands

- Run every command below, then ask for the independent review that R3 requires, with the invariants and the threat model, and not with the conclusions.

## Testing Strategy

### Unit Tests

- `Test_EvmCode.hs`: each refused opcode; the same byte as data of a `PUSH`; a `PUSH32` cut off by the end; bytes after `STOP`; unknown opcodes; an unknown opcode followed by `7f` and a refused opcode, which must be reported as not certain; an empty string.
- Goldens `hs/t/y/evm_read_{address,code,maybe,branch}` in both `.rsh` and `.verum`, with their lines of `vr_assumptions`.

### Integration Tests

- The Foundry tests of step 7, on `paris`, `cancun`, `prague` and `osaka`.
- The emitted `.sol` compiles on its own with solc 0.8.26 for `paris`.
- `verum-interp` stops with exit code 3 on the example.

### Negative Cases

| Invariant | What is tried | What must be seen |
|---|---|---|
| 1 | the false claims of step 3 | each fails to verify, with a witness |
| 2 | code at the address that writes, sends ETH, logs or creates (placed with `vm.etch`); ETH sent to `receive` during a read | the step reverts; the balance is unchanged |
| 3 | answers of 0, 1, 31, 33 and 64 bytes and 1 MB; `INVALID`; a sweep over gas limits for a valid signature | revert, or `None` only for 0 bytes with `Maybe`. In the sweep, each run either reverts or gives `Some(1)`, never `None` |
| 4 | deploy on each hardfork without the feature; an example with a wrong answer | the deployment reverts |
| 5 | the `SELFDESTRUCT` helper, reached later and from a factory | the compiler refuses it. Every opcode in the refused list has a golden or unit test |
| 6 | count the reads in the source and in the report | equal, after duplicates |
| 7 | arguments of each allowed type, with an address that returns its input | the example and the step send the bytes that the test computed itself |
| 8 | compare with the digests of step 1 | no difference |
| 9 | a read that reverts, in a branch that is not taken; two equal reads of an address that counts gas left | no revert; both calls appear in the trace |
| Refusals | one golden for each row of the table | the error and its line |

### Edge Cases

- `Bytes(48)` arguments, which are stored in two parts; `Bytes(128)` answers.
- A read inside a `fn`, in a loop that is unrolled, and in a `reduce` case.
- Two declarations with the same bytes; one declaration that is never used.
- An answer that the program ignores.
- A contract created by another contract, and one with tokens, whose lock is already on.
- The compiler's fallback without `viaIR`, and without the optimizer.

## Acceptance Criteria

1. A Verum program that uses `address` for P-256 verifies, and on `osaka` its contract accepts a valid signature and refuses an altered one. *Not met if* either answer is wrong.
2. A Verum program that uses `code` for `CLZ` verifies, its `.sol` compiles with solc 0.8.26 for `paris`, and on `osaka` it agrees with a plain loop on 1,000 random values, 0 and `UInt.max`. *Not met if* one differs.
3. Each of these contracts reverts when deployed on a hardfork without its feature. *Not met if* it deploys.
4. None of the false claims of step 3 verifies, alone or in a branch, and `invariant balance() == 0` does with a read in the loop. *Not met if* one false claim verifies.
5. No code at an address, and no gas limit, changes the contract's state or balance, or turns a valid signature into `None`. *Not met if* the tests for invariants 2 and 3 find one.
6. Every program in the table of refusals is refused with its error, and both errors are documented. *Not met if* a row lacks a passing golden or unit test.
7. `verify.json` lists every read, and names the opcodes that the compiler does not know. *Not met if* a read is missing.
8. Programs without `evmRead` give the same `.sol`, ABI and error table as before. *Not met if* a digest differs.
9. The example is checked in CI, and the guides say what is trusted and what is not covered. *Not met if* CI passes with the example broken.
10. Someone who did not write the change has reviewed `Verify/`, `Connector/` and `EvmCode.hs` and recorded what they tried. *Not met if* there is no such record.

## Validation Commands

Execute every command to validate the feature works correctly with zero regressions.

- `cd hs && make expand` — the generated files are still made.
- `cd hs && make hs-build` — builds; look for warnings about missing cases.
- `scripts/check-goldens.py` — the whole Haskell test suite, for ETH and ALGO (needs Docker).
- `cd examples/evm-features-verum && reachc --disable-reporting --sol index.verum && ./foundry-test/run.sh` — the feature from end to end.
- `cd examples/sha256-rawcall && reachc --disable-reporting --sol index.rsh && ./foundry-test/run.sh` — raw calls still work.
- `scripts/check-verified-examples.sh` — the curated examples.
- `scripts/check-verum-playground.sh` and `scripts/check-verum-guards.py` — the Verum playground.
- `scripts/check-verum-regressions.py` — the corrections to the verifier.
- `scripts/check-verum-differential.sh --self-test && scripts/check-verum-differential.sh` — against the reference interpreter.
- `scripts/check-verum-grammar.sh` — the new `.verum` files fit the grammar (needs Java).
- `scripts/check-help-links.py` — the new errors link to documentation that exists.
- `cd hs && make hs-format && git diff --exit-code` — formatting, after committing.
- `make sh-lint` — the new shell script.
- `cd docs && make build` — the documentation (needs Docker).

## Work Breakdown

**Complexity**: M — 9 steps; 4 entries under New Files; no migration and no external integration.
It crosses three risk areas (`Eval/`, `Verify/`, `Connector/`), which the rubric counts towards XL and a split of the spec.
I kept one spec, because any new primitive has to touch all three and two specs would each do so.
The split is between tickets instead: 1 and 2 can be reviewed and shipped apart, and 1 is useful alone.
**Recommended tickets**: 4
**Project**: EVM features beyond the pinned solc

| # | Title | Type | Scope | Domain | Priority | Depends On | AC |
|---|---|---|---|---|---|---|---|
| 1 | Read precompiles and system contracts with `Contract.evmRead` | feature | Steps 1 to 4 and 9: the `address` form with its proofs, Solidity, refusals, errors, goldens and P-256 tests | solidity | 2 | — | 1, 3, 4, 5, 6, 7, 8, 10 |
| 2 | Run EVM code that solc does not know with `Contract.evmRead` | feature | Steps 5, 6 and 9: the `code` form, the check of its opcodes, helpers, goldens and `CLZ` tests | solidity | 2 | 1 | 2, 3, 5, 6, 7, 8, 10 |
| 3 | Add a Verum example of EVM features, tested on several hardforks | feature | Step 7: the example, its rejected variant, the attacks, CI | ci-cd | 3 | 2 | 1, 2, 3, 5, 9 |
| 4 | Document how to use EVM features and what stays trusted | chore | Step 8: guides, capability matrix. The reference for each form ships with 1 and 2 | docs | 3 | 2 | 9 |

## Notes

### Decisions

All five were approved on 2026-12-25, as recommended.

1. **Only reads.** Approved. Opcodes that change state are left out, and `TLOAD` and `TSTORE` with them. This is the largest limit on "any opcode", and what keeps the proofs true.
2. **A failure always reverts.** Approved. The alternative is a flag, as in `rawCall`, with the gas rules that it needs.
3. **An `example` is required.** Approved. For values that change, such as `BLOBBASEFEE`, only the arguments are given, and the constructor checks that it runs and the size.
4. **Unknown opcodes are allowed, and reported.** Approved, also so that programs can use experimental versions of Ethereum. Refusing them would be safer, and would need a compiler release for each new opcode, which is the problem to solve.
5. **Also available in `.rsh`.** Approved: it costs nothing, because Verum is lowered to it.

### Other notes

- No new library is needed.
- `evmVersion: paris` does not change, so nothing about the pin needs a new approval.
- The prototype was a throwaway in Solidity. No compiler code has been written, and the primitive has not been run through the verifier. What step 3 must show is therefore open.
- `verify.json` keeps `vr_schemaVersion` `"1.0"`: `evmRead` is a new value of `ba_kind`, and no field changes. A pipeline that requires an empty `vr_assumptions` will refuse these programs, which is right.
- After approval, the Lean model and the reference interpreter can stay without this feature; both already leave out calls to other contracts.
- Possible later: arguments whose size is not known in advance, reads in views, and `evmVersion` as an option.
