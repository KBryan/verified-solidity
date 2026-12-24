# Feature: generated contracts refuse stray ETH

Status on 2026-12-24: **approved**, with the recommendations under [Decisions](#decisions), and implemented.
This is item 2 of the plan to close the gaps in Verum. It changes every ETH contract, from `.rsh` and `.verum` alike.

## Feature Description

A generated contract accepts ETH only through the functions of the program.
A plain send and a call to a function that does not exist both revert, before, during and after the program.
There are two exceptions, for programs that need them: a remote call that may send ETH back, and `getUntrackedFunds()`.

## User Story

As someone who sends ETH to a contract, or calls it from a script
I want a mistake to fail
So that I do not lose the money, or think that the call worked

## Problem Statement

`hs/src/Reach/Connector/ETH_Solidity.hs` (`solProg`) puts this in every contract:

```solidity
receive () external payable {}
fallback () external payable {}
```

Reproduced on `main` at `31b90e9`, in Foundry, with contracts from the compiler:

| Call | Result today |
|---|---|
| Plain send, to a running or an ended contract | accepted; the ETH can never leave |
| `nope()`, a function that does not exist | **succeeds** |
| `nope()` with ETH | succeeds, and keeps the ETH |

The second row also hides bugs in tests.
While reproducing the first findings, a test of mine called a numbered function with the wrong argument type. It passed, and had done nothing.

The program's own accounting is not affected: stray ETH is not part of `balance()`.
This is finding F7 of `research/verum/evaluation/README.md`, where `test_known_limit_stray_ether_is_accepted_and_stays` records it.

## Solution Statement

### No `fallback`

It is removed from every contract. Solidity then reverts on an unknown selector, with or without ETH.

### Who needs `receive`

I looked for every way in which a program can use ETH that arrives outside its own functions:

| Source | Legitimate? | Why |
|---|---|---|
| A remote call with `.bill(n)` for ETH, or `.withBill()` | **yes** | the amount that came back is checked, or given to the program |
| `Contract.rawCall` | **yes** | what came back is added to `balance()` |
| Any other remote call | no | the program already enforces that nothing came back (`remote bill check`), so the step reverts today |
| `getUntrackedFunds()` | **yes** | the program takes in what was sent |
| `getUntrackedFunds(token)` | no | only a token's balance is read |
| `new Contract(...)` | no | ETH sent by the child's constructor is not counted, so it is lost today |
| A token's functions | no | same |
| A JavaScript frontend | no | `js/stdlib` never sends plain ETH to a contract; `stdlib.transfer` is called by the user's own code |

The compiler already knows the first two rows: `dwb_net_billed` of the call, or a remote call without a function name (`rawCall`).

### What is emitted

| The program has | `receive` accepts |
|---|---|
| neither | 0 wei only |
| a remote call that may send ETH back | 0 wei, or any amount **while such a call runs** |
| `getUntrackedFunds()`, with or without such a call | any amount, 0 included, until the program ends |

For the second row, `locked` changes from a `bool` to a `uint8`, in the same storage slot:

| `locked` | Meaning |
|---|---|
| `0` | open |
| `1` | held: no entry point may run |
| `2` | held, and the call that runs now may send ETH back |

```solidity
receive () external payable { reachRequire(msg.value == 0 || locked == 2, N); }        // remote call
receive () external payable { reachRequire(current_step != 0, N); }                    // getUntrackedFunds
```

- A remote call sets `2` if it may bring ETH, and `1` if not. Entry points require `0`, as they require `! locked` today.
- `current_step` is `0` only once the program has ended.
- **For items 3 and 4:** token transfers and payouts will hold `1`, so `receive` stays closed while they run. This is why a `bool` is not enough.
  In a program with `getUntrackedFunds()` it stays open, because `receive` cannot afford to read `locked`. Item 4's spec must say what happens to ETH sent back during the last payout.

### Why 0 wei is accepted

I first tried a contract with no `receive` at all.
It breaks a remote call whose callee sends its caller **0 wei**, which works today.
A Reach contract does this whenever it runs `transfer(x).to(this)` with `x` equal to 0.
No money is lost by accepting nothing, and a call with no data is not a misspelled function.

### 2,300 gas

A contract that pays with `.transfer`, as every Reach contract does until item 4, gives `receive` 2,300 gas.

- **Remote call:** `locked` was written in the same transaction, so reading it is cheap. Accepted in the prototype.
- **`getUntrackedFunds()`:** `current_step` is usually read for the first time, which costs 2,100. The prototype needs 2,190 gas with `via_ir`, and 2,215 without. It fits, **with 85 to spare**.
  A separate test for 0 wei would raise that to 2,240, so it is left out: such a contract refuses even 0 wei after it ends.
  Checking `locked` as well would not fit, so `receive` stays open during its remote calls without a bill, which still check that nothing came.
  If a network raised the price of a storage read, such a contract would refuse `.transfer`. A sender that forwards more gas would still work.

## Measurements

I edited emitted Solidity by hand to try this, with `solc` 0.8.26 for `paris`, each call in its own transaction (`forge test --isolate`), with and without `via_ir`.
The results were the same both ways.

| What the callee does during the call | `.withBill()` | `rawCall` | no bill |
|---|---|---|---|
| Nothing | ok | ok | ok |
| Sends ETH with 2,300 gas, itself or through another contract | ok, counted | ok, counted | reverts, as today |
| Sends 0 wei | ok | ok | ok |
| Sends ETH **with data** | **reverts; accepted today** | the callee's send fails; **accepted today** | reverts, as today |
| Forces ETH with `selfdestruct` | ok, counted, as today | ok, counted, as today | reverts, as today |

| Runtime bytecode, in bytes | Today | New |
|---|---|---|
| Program with three remote calls | 4,780 | 4,849 |
| The same, with the simple `receive` | 4,780 | 4,825 |
| Program with `getUntrackedFunds()` | 1,455 | 1,502 |

A plain send to the last one costs about 2,100 gas more. Other calls change by a few gas at most, which the implementation must measure.

## Existing programs affected

I compiled all 620 programs in `examples/`, `hs/t/y/` and `research/`.
575 of them give Solidity, 631 contracts in all, and every one has both functions today.
The other 45 give none: 37 do not verify or compile, nearly all on purpose, 3 need a package from the network, and 5 compile without emitting Solidity.

| New `receive` | Contracts | Which |
|---|---|---|
| While a remote call may send ETH back | 10 | `remote`, `remote-rsh` (`mainC`), `ctc-reach-app` (`main` and `xtra`), `sha256-rawcall`; and in `hs/t/y`: `gh-1183`, `remote-ALGO-simStandins-2` and `-3`, `remote_branches`, `sol_only_token_payment` |
| Until the program ends | 4 | `getUntrackedFunds1`, `getUntrackedFunds2`, `pq-authority-account` (`main` and `inspect`) |
| 0 wei only | 617 | all others, including every Verum program |

The bytecode of all 631 changes.
The frontends of `getUntrackedFunds1` and `getUntrackedFunds2`, and the Foundry tests of `pq-authority-account`, send plain ETH on purpose, and keep working.
In the repository's Foundry tests, I found only `Balance.t.sol` expecting a stray send or a wrong name to succeed.

**Behaviour that changes for users**

- A script or test that relied on a wrong call "succeeding" now fails.
- A remote contract that sends ETH back **with data** is refused.
- A callback that returns nothing and that the program does not declare, such as ERC-677's `onTokenTransfer`, was silently accepted and now reverts. Declare it as an `API`.
- The ABI loses its `fallback` entry.
- Contracts that are already deployed do not change.

## Relevant Files

- `hs/src/Reach/Connector/ETH_Solidity.hs`: `solProg` (the two functions, the `locked` field), the `DLE_Remote` case, `CLEmitPublish` (`! locked`). **High risk.**
- `examples/verum/foundry-test/test/Balance.t.sol`: `send`, the F7 test, and the two surplus tests, which must use forced ETH.
- `docs/src/guide/verified-solidity-programming/index.md` ("Stray ether is accepted and lost"), `docs/src/guide/verum-guarantees/index.md`, `docs/src/rsh/compute/index.md` (`getUntrackedFunds`), `docs/src/rsh/consensus/index.md` (`bill`, `withBill`, `rawCall`), `docs/src/networks/index.md`, `docs/src/changelog/index.md`.
- `examples/verum/README.md`, `research/verum/evaluation/README.md` (F7), `research/verum/capability-matrix.md`, `research/verum/compiler-correctness.md`.

The grammar, the parsers and the editor do not change.

### New Files

- `examples/stray-ether/`: programs with each kind of remote call and with `getUntrackedFunds()`, a hostile callee, and Foundry tests.

## Contract

**Risk**: R3.
Too loose, and ETH is lost as it is today. Too strict, and a contract cannot be paid what it is owed, or a step that must happen reverts and money is stuck.

**Invariants**:

1. After any call that was not forced, the contract's ETH has changed only by what the program recorded, or by what `getUntrackedFunds()` can still take in.
2. An unknown selector reverts in every state, with or without ETH.
3. `locked` is `0` between transactions. A step that reverts leaves it as it was.
4. `locked` is `2` only while a remote call that may bring ETH runs.
5. What the verifier is told does not change: `hs/src/Reach/Verify/` and `hs/smt2/` are not touched, and no `assume` is added.
6. A program's functions, its theorems and its TEAL are the same as before.

**Refusals**:

| Call | When |
|---|---|
| ETH with no data | always, except in the two cases above |
| Unknown selector | always, also from the callee of a remote call |
| ETH with no data, to a program with `getUntrackedFunds()` | after it has ended |
| A program's function, called during a remote call | always, as today |

**Failure behaviour**:

- A refused send reverts, so the sender keeps the ETH.
- If a callee's own send is refused and it reverts, a named remote call reverts the whole step. A `rawCall` reports failure, and the program goes on.
- If the callee fails, `locked` is restored with the rest of the state.

**What cannot be refused**:

- ETH forced in by `selfdestruct`, by block rewards or withdrawals sent to the address, or sent to the address before it is deployed.
- Anything that arrives **while the constructor runs**. The contract has no code yet, so the network accepts every call to it. I confirmed this with a `receive` that always reverts: a callee's ETH arrived, with and without data. A call without a bill still rejects the step.
- ETH sent to a program with `getUntrackedFunds()` after its last use of it, and before its end. The compiler does not know which use is the last.

**ETH and ALGO**: ETH only, and the networks that use the same contracts, such as Conflux.
On Algorand a payment is a transaction of its own, which needs no approval from the contract, so the contract cannot refuse it.
Extra funds there go to the deployer when the application ends, or to whoever `getUntrackedFunds()` names (`docs/src/networks/index.md`).

**Simpler alternatives rejected**:

- *Remove both functions from every contract.* Breaks `.withBill()`, `rawCall`, `getUntrackedFunds()`, and callees that send 0 wei.
- *Remove only `fallback`.* Fixes misspelled calls, and still loses plain sends.
- *Keep `locked` a `bool`, and accept while it is set.* Safe today, because a call without a bill checks that nothing came. But item 4 will set the lock during payouts, and `receive` would open for them.
- *Accept only from the contract that is being called.* A callee may pay through another contract, such as WETH or a router, and this works today. It would also need another storage read.
- *An option that keeps the old behaviour.* Nobody can use the ETH that it would accept. A program that wants it has `getUntrackedFunds()`.
- *Let `getUntrackedFunds()` programs accept always.* Leaves a wide gas margin, but loses whatever is sent after the end.

## Implementation Plan

### Phase 1: Foundation
Failing Foundry tests, and the Solidity of every program saved for comparison.

### Phase 2: Core Implementation
The `locked` states, then `receive`, then the removal of `fallback`.

### Phase 3: Integration
Tests that expect the old behaviour, docs, and the measurements.

## Step by Step Tasks

### 1. Write the failing tests
- Write `examples/stray-ether` and change `Balance.t.sol` to expect refusal. Record how each fails on `main`.

### 2. Give `locked` its three states
- With `receive` unchanged, all tests of remote calls must still pass.

### 3. Emit `receive` by need, and remove `fallback`
- Decide by what the emitted code contains, after optimisation.

### 4. Compare the emitted Solidity
- For every program, the difference must be only the `locked` type and values, `receive`, `fallback` and message numbers. Explain anything else.

### 5. Replace the F7 test and update the docs

### 6. Measure gas and bytecode, and run the validation commands

## Testing Strategy

### Unit Tests
A check over the Solidity of every program: no `fallback`, and the `receive` that its remote calls and `getUntrackedFunds()` call for.

### Integration Tests
- Every playground program: a plain send, a wrong name, and a wrong name with ETH all revert before, between and after its steps. `Balance.t.sol` already visits these points.
- Each row of the table under [Measurements](#measurements), from compiled programs.
- `getUntrackedFunds1` and `getUntrackedFunds2`: ETH sent with `.transfer` is swept, as their frontends expect.
- `pq-authority-account`, `sha256-rawcall`, `erc1155-companion`, `erc8001-atomic-swap` and `verified-solidity-interop`: their Foundry tests pass unchanged.

### Negative Cases
Each is made in a scratch build, and a test must fail:
- `fallback` restored; `receive` accepts always; `receive` never accepts; a call without a bill sets `2`; `locked` left at `2` after a call.

### Edge Cases
- Two remote calls in one step, one with a bill and one without.
- A callee that sends ETH twice, or 0 wei, or through another contract.
- A callee that calls a function of the program with ETH, which the lock must refuse.
- A remote call in the constructor.
- Forced ETH at every point, which must still change nothing.

## Acceptance Criteria

1. Plain and misnamed sends revert before, during and after every playground program.
2. An unknown selector without ETH reverts too.
3. Forced ETH still changes nothing.
4. A callee can return ETH with only 2,300 gas, for `.bill`, `.withBill()` and `rawCall`.
5. The `getUntrackedFunds` programs still work, take a 2,300-gas send, and refuse ETH after they end.
6. The F7 `test_known_limit_*` test is replaced by one that expects refusal, and the guides say what is refused and what cannot be.
7. Every existing program has the same theorems, TEAL and functions, and its Solidity differs only as step 4 allows.
8. Each negative case above is caught.
9. The change in gas and bytecode is reported.

## Validation Commands

```bash
cd hs && make expand && make hs-build
scripts/check-goldens.py
scripts/check-verum-playground.sh
python3 scripts/check-verum-guards.py
scripts/check-verified-examples.sh
python3 scripts/check-verum-smartbugs.py
for d in examples/*/foundry-test; do [ -x "$d/run.sh" ] && "$d/run.sh"; done
cd hs && make hs-format
make sh-lint      # if a script changed
```

A person must also read the emitted Solidity of one program of each kind.

## Work Breakdown

**Complexity**: M — 6 steps, one new example, one High-risk file plus docs, no migration of deployed contracts and no external integration.
**Recommended tickets**: 1.
The rubric suggests 3 to 5, but the parts are not safe apart, and the task asks for one pull request for each item.

| # | Title | Type | Scope | Domain | Priority | Depends On | AC |
|---|---|---|---|---|---|---|---|
| 1 | Refuse stray ETH in every generated contract | feature | Steps 1 to 6 | solidity | 1 | — | 1 to 9 |

It does not depend on item 1 (#112), but both edit the guarantees page and the changelog.

## Decisions

All three recommendations were accepted.

1. **Accept plain calls that carry 0 wei?** I recommend yes. Your task says that plain *ETH* must revert, and this carries none. Refusing them breaks callees that send 0 to their caller.
2. **May programs with `getUntrackedFunds()` refuse ETH after they end, although this leaves only 85 gas to spare when they are paid with `.transfer`?** I recommend yes: otherwise that ETH is lost.
3. **Are Foundry tests for token-only examples left to item 3?** I recommend yes. Your validation list asks for a test of every example that uses tokens. This change does not touch token code, so for those I would only compare the Solidity.
