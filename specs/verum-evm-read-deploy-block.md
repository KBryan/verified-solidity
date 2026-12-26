# Feature: examples of `Contract.evmRead` that use the block of the deployment

Status on 2026-12-26: **approved**, with all three [decisions](#decisions) as recommended. It is implemented, and waits for the independent review. It changes the approved spec [verum-evm-features.md](verum-evm-features.md), in the places listed under [Changes to the approved spec](#changes-to-the-approved-spec).

## Feature Description

`Contract.evmRead` requires an `example`, which the constructor runs, so that a contract cannot be deployed where the feature is missing.
Today every value in it is fixed when compiling.
This lets an example also use three values of the block in which the contract is deployed:

| Written as | Where | In the emitted Solidity |
|---|---|---|
| `"block.timestamp"` | an argument of type `UInt` | `block.timestamp` |
| `"block.number - 1"` | an argument of type `UInt` | `block.number - 1` |
| `"blockhash(block.number - 1)"` | the answer, of type `Digest` | `blockhash(block.number - 1)` |

```verum
// EIP-4788: beacon roots
let beaconRoot = Contract.evmRead({
  address: 0x000F3df6D732807Ef1319fB7B8bB8522d0Beac02,
  takes: [UInt], gives: Digest,
  example: [["block.timestamp"]]
})

// EIP-2935: block hashes
let oldBlockHash = Contract.evmRead({
  address: 0x0000F90827F1C53a10cb7A02335B175320002935,
  takes: [UInt], gives: Digest,
  example: [["block.number - 1"], "blockhash(block.number - 1)"]
})
```

Only the example changes. The program cannot use these strings anywhere else, and the arguments of a read in a step stay as they are.

## User Story

As a developer whose Verum program reads beacon roots or old block hashes
I want an example that is right on whatever day the contract is deployed
So that verified code can be deployed later, again, or by a factory, without being changed and compiled again

## Problem Statement

The system contracts of EIP-4788 and EIP-2935 forget: a beacon root after 8191 slots, about 27 hours, and a block hash after 8191 blocks.
Once they have forgotten the block in the example, the constructor reverts.
So for each deployment the author must put in a recent block, compile, verify and deploy within that time. This has three costs:

- The source and the bytecode differ for each deployment, so what was reviewed is not exactly what is deployed.
- A contract that creates such a contract (`new Contract`) stops being able to after that time, for ever.
- It cannot be tested on a test network one day and deployed unchanged two days later.

## Solution Statement

Accept the three strings in the table in `example`, and emit the Solidity expression in place of the number.
The constructor already runs the example, so nothing else moves.

### Why these values are always known

- **Beacon roots:** before any transaction of a block, the chain stores the root under that block's own timestamp. So the time of the block that deploys is always there.
- **Block hashes:** in the same way it stores the hash of the parent, and the contract answers for `block.number - 8191` to `block.number - 1`. So the parent is always there.

### Why block hashes need an answer too

The two system contracts fail differently on a chain where their code is present, but which never makes the call that feeds them.
Anyone may be able to put that code there, because both EIPs deploy it with an ordinary transaction that needs no secret key.

| | Without that call |
|---|---|
| EIP-4788 | keeps the timestamp with each root, sees that it does not match, and reverts |
| EIP-2935 | checks only that the number is in range, and **answers zero** |

So `example: [["block.number - 1"]]` alone would let a contract be deployed that reads zero for every block.
The EVM itself knows the parent's hash, through an opcode that solc does have, so the constructor can compare the two. That is what the third string is for.

### What was tried

On 2026-12-26, the Solidity that `reachc` emits for `beacon-root.verum`, and for the same program with the address of EIP-2935, was changed by hand as in the table above.
It was compiled by solc 0.8.26 for `paris`, and run in Foundry with the exact code of both system contracts from their EIPs.

| Case | Example | Deploys |
|---|---|---|
| EIP-4788, on the day, a day later, and a year later | `"block.timestamp"` | yes, yes, yes |
| The same, a day later | today's fixed timestamp | no |
| EIP-4788, no code at the address | `"block.timestamp"` | no |
| EIP-4788, code there, but never fed | `"block.timestamp"` | no |
| EIP-2935, now and ten million blocks later | number and hash | yes, yes |
| EIP-2935, code there, but never fed | number only | **yes: the gap described above** |
| EIP-2935, code there, but never fed | number and hash | no |
| EIP-2935, fed with another hash | number only | **yes** |
| EIP-2935, fed with another hash | number and hash | no |
| In block 0 | number, with or without hash | no: `block.number - 1` reverts |

Without `viaIR` it also compiles, but was not run.
No real network was used. Chains that are not Ethereum were not tried, and some give `block.number` or `blockhash` another meaning; there the deployment may revert, or the example may test less than it seems to.

### Rules

- The string must be exactly one of the three. Others are refused, and the message lists those that fit in that place.
- `"block.timestamp"` and `"block.number - 1"` are for an argument of type `UInt`. In a `Bytes(15)` argument, `"block.timestamp"` stays what it is today, 15 bytes.
- `"blockhash(block.number - 1)"` is for the answer, where `gives` is `Digest`. It has 27 characters, so it cannot be confused with the 32 bytes of a `Digest`.
- An answer stays optional where it is optional today. See [decision 2](#decisions).
- Every other rule for `example` stays: with a `Maybe` it must have an answer.
  The hash can be that answer, for `Maybe(Digest)`, as `Maybe(Bytes(27)).Some("blockhash(block.number - 1)")`, because the type that the `Maybe` names is not compared. Written with `Maybe(Digest).Some`, any text is refused with `RE0088`. Neither system contract needs a `Maybe`.

### Decisions

| # | Question | Decision |
|---|---|---|
| 1 | Write them as strings, or as new names such as `Contract.deployTime`? | **Strings.** Today they are already refused with `RE0146`, so no program changes its meaning. A name would be a value that a program could use elsewhere, and each such use would have to be refused. `code` is also a string |
| 2 | Refuse `"block.number - 1"` without an answer? | **No, but warn of it in the reference.** An example without an answer is allowed today for the same reason, that some answers cannot be known. Refusing it would also stop a read that takes a block number and gives something other than a hash |
| 3 | Include the parent's hash now, or only the time and the number? | **Now.** Without it, the example for EIP-2935 would accept a chain where every answer is zero |

### Changes to the approved spec

When this is implemented, change these places in `verum-evm-features.md`, and refer to this file:

| Place | Today | Then |
|---|---|---|
| Contract, refusals | an example has values that are known when compiling | or one of the three values of the block that deploys |
| What the author still has to get right | `example` tests one case at deployment | also: with a value of the block, it is another case in each deployment |
| Step 7 | beacon roots have their own program, because of the 27 hours | that reason is gone; the program stays as it is, apart from its example |

The five decisions that were approved on 2026-12-25 stay: only reads, a failed read reverts, an example is required and the constructor runs it, unknown opcodes are allowed and reported, and it works in `.rsh` too.

## Relevant Files

- `hs/src/Reach/AST/DLBase.hs`: `DLEvmLit`, with `EL_UInt` and `EL_Bytes`, gets one constructor for a value of the block.
- `hs/src/Reach/Eval/Core.hs`: `evalEvmRead`. Its local function `lit` reads the arguments and the answer alike, so it needs to know which one it has.
- `hs/src/Reach/Connector/ETH_Solidity.hs`: `litPieces` in `solEvmTarget`. `_reachEvmTry` and the rest do not change.
- `hs/src/Reach/Verify/`: no change. The verifier never looks at the example.
- `hs/src/Reach/EvmCode.hs`: no change.
- `examples/evm-features-verum/`: `beacon-root.verum`, `README.md`, `foundry-test/Beacon.t.sol` and `run.sh`.
- `docs/src/rsh/consensus/index.md`, `docs/src/guide/verum/index.md`, `docs/src/guide/verum-guarantees/index.md`, `docs/src/changelog/index.md`.

### New Files

- `examples/evm-features-verum/block-hash.verum`, for EIP-2935.
- `examples/evm-features-verum/foundry-test/Deploy.t.sol`, with `deploy.verum` and `number-only.verum`, which it tests.
- Goldens in `hs/t/y/` and `hs/t/n/`, with the prefix `evm_read_deploy_`.

## Contract

**Risk**: R3. A mistake could let a contract that holds money be deployed where its reads mean nothing. The repository rates `hs/src/Reach/Connector/` High and requires human review for it.

**Invariants**:

1. A deployed contract has run every example successfully, in its constructor. (Invariant 4 of the approved spec, unchanged.)
2. The verifier learns nothing from an example, and nothing from these values.
3. The values are read once, in the constructor. No code that runs later depends on them.
4. The example sends `block.timestamp` and `block.number - 1` as 32 bytes, like any other `UInt`.
5. A program without these strings gives the same `.sol`, ABI, error table and report as before, byte for byte.

**Refusals**, all with `RE0146`, before anything is emitted:

| Program | Why |
|---|---|
| Any other string for a `UInt` or a `Digest`, such as `"block.number"`, `"block.number-1"` or `"msg.sender"` | not one of the three |
| The time or the number as an answer | nothing known needs it |
| The hash as an argument, or as the answer where `gives` is not `Digest` | the same |
| One of them in `address`, `code` or `takes` | already refused today |
| One of them as an argument of a read in a step | already refused, because a string is not a `UInt` |

**Who can influence it**: whoever deploys chooses the block, and whoever builds the block chooses its time within the rules of the chain.
Neither can make a missing feature pass, because the system contract has to agree with the block.
Someone who controls the code at the address can pass any example; that is so today, and the address stays trusted and reported.

**Failure behaviour**: as today. If the example fails, the deployment reverts and no contract exists. In block 0 it reverts without one of our error numbers.

**What gets weaker**: a fixed example with a fixed answer compares with a value that the author has seen. `"block.timestamp"` has no answer to compare with, so it shows only that something at the address accepts this time and gives 32 bytes. The example in `beacon-root.verum` has no answer today either, so nothing is lost there.

**Simpler alternatives rejected**:

| Alternative | Why not |
|---|---|
| No change, and compile again for each deployment | the costs in the [Problem Statement](#problem-statement) |
| Make `example` optional | contracts could then be deployed where the feature is missing, which the approved spec forbids |
| Give the example to the constructor when deploying | it changes the constructor's ABI, and whoever deploys could give one that shows nothing |
| Allow any Solidity expression | it could call other contracts, and the compiler cannot check it |
| Read `block.timestamp` with `code` | it does not help: the example itself is still fixed |

## Step by Step Tasks

IMPORTANT: Execute every step in order, top to bottom.

### 1. Record the baseline

- Run `scripts/check-goldens.py`, and keep the emitted files of the examples for invariant 5.

### 2. Read the strings in `evalEvmRead`

- Add the constructor to `DLEvmLit`, and accept each string only in its place.
- Name the strings that fit in the message for the others.
- Add the goldens for the refusals, in `.verum`, and one that is accepted in `.rsh`.

### 3. Emit them

- One more case in `litPieces`. Do not add a function to the emitted code.
- Add goldens for the accepted programs, and compare the baseline.

### 4. Change the example and test it

- Use `"block.timestamp"` in `beacon-root.verum`, and remove its warning and that of the README.
- Add `block-hash.verum`.
- Put the cases of [What was tried](#what-was-tried) in the Foundry tests. `testTheExampleIsForgotten` becomes a test that the contract still deploys after a year.
- Foundry's `vm.setBlockhash` also writes to the contract of EIP-2935, if its code is there. Call the contract as the system does to give it another hash.

### 5. Document it

- In the reference: the three strings, and that `"block.number - 1"` needs the hash as its answer.
- In the Verum guide, replace the bullet "An example is fixed when you compile".
- In `verum-guarantees`: such an example is another case in each deployment.
- A changelog entry, and the [changes to the approved spec](#changes-to-the-approved-spec).

### 6. Run the Validation Commands

- Then ask for the independent review that R3 requires.

## Testing Strategy

### Negative Cases

| Invariant | What is tried | What must be seen |
|---|---|---|
| 1 | each row of [What was tried](#what-was-tried) that must not deploy | the deployment reverts |
| 2 | a claim that an answer is the hash of the parent, without `enforce` | it does not verify |
| 3 | deploy, move on by a year, and read | the new block's answer |
| 4 | an address that returns its input | the 32 bytes of the time, and of the number minus one |
| 5 | compare with the baseline | no difference |
| Refusals | one golden for each of the first three rows | `RE0146`, and the strings that fit |

### Edge Cases

- `"block.timestamp"` in a `Bytes(15)` argument is still 15 bytes.
- `Maybe(Digest)` with the hash, written both ways.
- Two declarations that differ only in the example.
- A contract created by another contract, long after that one was compiled.
- Compiled without `viaIR`, and without the optimizer.

## Acceptance Criteria

1. `beacon-root.verum` deploys unchanged on two dates a year apart. *Not met if* either deployment reverts.
2. `block-hash.verum` deploys where EIP-2935 is active, and does not where its code is present but not fed. *Not met if* the second one deploys.
3. Neither deploys where there is no code at the address. *Not met if* one does.
4. Every refusal in the table has its error. *Not met if* a golden is missing or does not pass.
5. Programs without these strings give the same output as before. *Not met if* a file differs.
6. The guides no longer state the limit of 27 hours for deployment, and say what such an example does not show. *Not met if* `git grep "27 hours" docs examples` still finds that limit.
7. Someone who did not write the change has reviewed `Connector/` and `evalEvmRead`, and recorded what they tried. *Not met if* there is no such record.

## Validation Commands

- `cd hs && make expand && make hs-build`
- `scripts/check-goldens.py`
- `cd examples/evm-features-verum && reachc --disable-reporting --sol index.verum && ./foundry-test/run.sh`
- `scripts/check-verified-examples.sh`
- `scripts/check-verum-grammar.sh`
- `git grep -n "27 hours" -- docs examples`

## Work Breakdown

**Complexity**: S — six short steps, two new source files besides goldens, one subsystem (the example of `evmRead`), no migration.
**Recommended tickets**: 1. The compiler change, the example and the documentation describe one behaviour, and would contradict each other if they shipped apart.

| # | Title | Type | Scope | Domain | Priority | Depends On | AC |
|---|---|---|---|---|---|---|---|
| 1 | Let an example of `Contract.evmRead` use the block of the deployment | feature | Steps 1-6: the three strings, the example programs, the tests and the guides | solidity | 3 | — | 1-7 |

## Notes

- To use a value of another block, such as an older one, needs a new decision. No known system contract requires it.
- A contract that is already deployed is not affected.
- Found while writing this, and not part of it: for `gives: Maybe(Digest)`, `Maybe(Digest).Some(Bytes.fromHex("0x…"))` is refused with `RE0088`. The example has to be written as `Maybe(Bytes(32)).Some(…)`, which no documentation says.
- Found by the review, and added: EIP-2935 answers zero for a block from before the chain had it, so `block-hash.verum` also refuses a hash of zero in the step. That also covers a chain where `BLOCKHASH` itself gives zero, where the example passes.
