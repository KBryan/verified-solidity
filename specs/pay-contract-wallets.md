# Feature: pay smart-contract wallets

Status on 2026-12-24: **approved**, with the recommendations under [Decisions](#decisions-needed). No compiler code has been written: it waits for #116.
This is item 4 of the plan to close the gaps in Verum. It changes `.rsh` and `.verum` contracts alike.
It needs item 3 ([#116](https://github.com/KBryan/verified-solidity/pull/116)), which holds the lock for a whole step. This branch starts from it, and **no code may be written before it is merged**.

## Feature Description

A contract can pay ether to any account that accepts it, including a smart-contract wallet whose `receive` function does some work.
While it pays, nobody can call it again.

## User Story

As the author of a contract that pays its users
I want those with a smart-contract wallet to be paid
So that their money is not stuck, and does not hold up everyone else's

## Problem Statement

`transfer(x).to(addr)` becomes Solidity's `.transfer`, which forwards 2,300 gas.
That is not enough to write to storage, so a wallet that does so in `receive` refuses the money, and the step reverts.
The same can happen to an ordinary account that has delegated to a contract (EIP-7702).

The 2,300 gas also protects the contract: it is too little to call back with. Forwarding more without a lock is unsafe.

Reproduced in Foundry, with a contract proved to pay at most three claims of 1 wei, from the compiler of #116.
The middle column is its Solidity, edited by hand to use `.call`:

| The recipient | Today | `.call`, no lock | Proposed |
|---|---|---|---|
| does nothing | paid 1 | paid 1 | paid 1 |
| writes to storage | **reverts** | paid 1 | **paid 1** |
| claims again when paid | reverts | **paid 9** | paid 1, no entry |
| reads the view `claims()` when paid | reverts | reads the old number | refused |
| refuses | reverts | reverts | reverts |

## Solution Statement

### Pay with a checked call

A new function in `hs/sol/stdlib_reach.sol` replaces `.transfer`:

```solidity
function safeTransfer(address payable to, uint256 amt, uint256 errMsg) internal {
  bool ok;
  assembly ("memory-safe") { ok := call(gas(), to, amt, 0, 0, 0, 0) }
  reachRequire(ok, errMsg);
}
```

- All gas is forwarded, as the EVM allows: 63/64 of what is left.
- What the recipient returns is not copied. Solidity's own `.call` copies it even when it is ignored, and the caller pays for that.
- A failed payment reverts the step, with an error that names the line of the program. Today it reverts with whatever the recipient says.
- A payment of 0 still calls the recipient, as today.

### Hold the lock

Item 3 holds the lock for every step of a contract that uses tokens, remote calls or `new Contract`.
A contract that pays ether joins that list. Nothing else about the lock changes:

- It is taken before anything is called, and released after all state is saved, so it is held across every payout of the step.
- Every entry point that changes state refuses while it is held.
- Views, `_reachCurrentState()` and `_reachCurrentTime()` refuse too, as item 3 decided.
- `receive` of a contract with remote calls is open only in state `4`, and a payout runs in state `2`. So item 2's exception stays closed.

### Close `receive` in contracts that use `getUntrackedFunds()`

These accept ether until the program ends. `receive` checks `current_step != 0`, which uses 2,186 of the 2,300 gas that a sender may forward, so it cannot read `locked` as well.
With `.call`, a recipient could then send ether back while it is being paid.
If it did so in the last step, the program would end and that ether would stay in the contract: I tried it, and 50 wei stayed.

`locked` can answer both questions with one read, if it also records that the program has ended:

| `locked` | Meaning | Entry points | Views | `receive`, remote calls | `receive`, `getUntrackedFunds()` |
|---|---|---|---|---|---|
| `0`, `1` | open; never used, and used | run | run | closed | open |
| `2` | held: a step is running | refuse | refuse | closed | **closed** (open today) |
| `3` | held, during a remote call | refuse | run | closed | **closed** (open today) |
| `4` | held, during a remote call that may send ether back | refuse | run | open | open |
| `5` | **new**: the program has ended | refuse | run | | closed |

`0` cannot be seen by `receive`: the constructor is the first step, and there is no code to call before it is done. So the check is `locked == 1 || locked == 4`.

- Only contracts with `getUntrackedFunds()` for ether use `5`. In the others the last step leaves `1`, as in item 3.
- State `3` is a remote call without a bill. Ether that arrives during one reverts the step today, just after the call. Now it is refused at once.
- `receive` then uses 2,226 gas with `via_ir` and 2,238 without, so **74 and 62 are to spare**, where item 2 left 114 and 85.
  Reading `current_step` and `locked` uses 4,341, and refused a sender with 2,300 gas.

## Measurements

By editing emitted Solidity by hand, with `solc` 0.8.26 for `paris`, `via_ir`, each call in its own transaction:

| Gas | Today | Proposed | Change |
|---|---|---|---|
| Step that receives ether | 53,023 | 56,233 | +3,210 |
| One payout | 79,384 | 82,605 | +3,221 |
| Two payouts | 72,277 | 75,497 | +3,220 |
| Last step, with a payout | 77,687 | 80,934 | +3,247 |
| Deployment (approximate) | 1,930,438 | 1,959,155 | +28,717 |
| Plain ether to a contract with `getUntrackedFunds()` | 23,186 | 23,226 | +40 |

Almost all of the change is the lock: `.call` alone adds about 50.
A contract that already holds the lock for item 3 pays only that.

I made the same edits to all 179 contracts that pay ether, of the 631 that I compiled. All of them compile.
Runtime bytecode changes by between −117 and +489 bytes, with a median of +84, and none crosses the limit of 24,576.
`pq-authority-account` uses `getUntrackedFunds()` and makes no payouts. Its margin goes from 338 bytes to 310, and its 17 tests pass with the edit.

## Existing programs affected

| Change | Contracts |
|---|---|
| Pays ether, so `.transfer` is replaced | 179: 96 in `examples/`, 10 in `examples/verum/`, 56 in `hs/t/` and 17 in `research/` |
| Holds the lock for the first time | 147 of these |
| Views refuse for the first time | 12: `api-raw`, `rsvp-6-vevt`, `verified-bank`, `verified-crowdfund`, `verified-escrow-deadline`, `verified-name-registry`, `wisdom-14-modal`, the Verum level `07-merchant-shop`, and four in `hs/t/y` |
| `receive` reads `locked` in place of `current_step` | 5: `getUntrackedFunds1`, `getUntrackedFunds2`, `untracked` in `stray-ether`, and both contracts of `pq-authority-account` |

In the Verum playground, levels 05 to 12 and the treasury pay ether. No source changes.

**Behaviour that changes for users**

- Wallets that could not be paid now can be.
- A recipient's code runs with as much gas as the caller allows, so estimates vary with the recipient. A recipient can waste the gas of whoever pays for the step: one that never stops used 2,930,824 of 3,000,000. Today that costs almost nothing.
- A payout that fails gives a Reach error, not the recipient's message.
- Contracts that are already deployed do not change.

## Relevant Files

- `hs/src/Reach/Connector/ETH_Solidity.hs`: `solTransfer` (the call, and recording that the program calls out), `solReceive`, `CL_Halt` (state `5`), the states of `locked`. **High risk.**
- `hs/sol/stdlib_reach.sol`: the new function. **High risk.** `hs/sol/stdlib.sol` is generated from it.
- `examples/stray-ether/`: `untracked` during a payout and a remote call without a bill.
- `examples/verum/foundry-test/test/Liveness.t.sol`: the four `test_known_limit_*` about recipients that refuse stay, because a refusal still stops the step.
- `docs/src/guide/verified-solidity-programming/index.md` ("Ether payouts forward 2300 gas"), `docs/src/guide/verum-guarantees/index.md`, `docs/src/rsh/compute/index.md` (`getUntrackedFunds`), `docs/src/networks/index.md`, `docs/src/changelog/index.md`, `README.md`.
- `README.md` of `verified-bank`, `verified-escrow-deadline` and `verified-fee-splitter`, which name the 2,300 gas as a limit.
- `research/verum/capability-matrix.md`, whose row on re-entry relies on the 2,300 gas.

The grammar, the parsers and the editor do not change.

### New Files

- `examples/pay-wallets/`: the program above and one with `getUntrackedFunds()`, with Foundry tests and recipients that misbehave.
- [`specs/refused-payments.md`](refused-payments.md), written with this one: what to do when a recipient always refuses. It is not implemented.

## Contract

**Risk**: R3.
The 2,300 gas is what protects 147 contracts today. If the lock has a gap, a proved contract can be drained.

**Invariants**:

1. No contract pays with more than 2,300 gas unless every one of its steps holds the lock.
2. No entry point runs, and no view returns state, during a payout.
3. `receive` is closed during a payout, in every contract.
4. A step succeeds only if all its payments did.
5. Nothing that a recipient returns is copied into memory.
6. In a contract with `getUntrackedFunds()`, `locked` is `5` exactly when the program has ended, and `receive` works with 2,300 gas until then.
7. What the verifier is told does not change: no `assume` is added, and `hs/src/Reach/Verify/` and `hs/smt2/` are not touched.
8. A program's functions, theorems and TEAL are the same as before.

**Refusals**:

| Call | When |
|---|---|
| Any entry point | during a payout |
| A view, `_reachCurrentState()`, `_reachCurrentTime()` | during a payout |
| Ether without data | during a payout, and after the program ends |

**Failure behaviour**:

- If a recipient reverts, or runs out of gas, the whole step reverts, with `locked` and every other payment.
- A refused re-entry reverts the inner call. The recipient decides whether it then accepts the payment.
- If the caller gives too little gas for a recipient, the step reverts. It never counts as paid.

**What this does not cover**:

- **A recipient that always refuses still stops the step**, and everyone else paid in it. See [`refused-payments.md`](refused-payments.md).
- A recipient can waste gas, up to the limit that the caller sets.
- During a payout the recipient can call *other* contracts, and change them before the step calls them. The verifier already assumes nothing about what a remote call returns, so proofs hold.
- A recipient can force ether in, as with `selfdestruct`, during a payout. The recorded balance does not change.
- The lock covers one contract. Two that trust each other's state are not covered.

**ETH and ALGO**: ETH only.
On Algorand a payment is an operation of the ledger. It runs no code of the recipient, so there is nothing to forward and nobody to call back.

**Simpler alternatives rejected**:

- *Keep `.transfer`.* Safe, and leaves such wallets unpaid. Its safety also depends on gas prices, which networks have changed before.
- *`.call` without the lock, with the state saved first.* A step may pay, then call others or read balances, in the order the program gives. The state is not known until the end.
- *A limit on the gas forwarded, such as 100,000.* Bounds what a recipient can waste, but whoever pays that gas has chosen to run the step, and can set a limit. Any number would exclude some wallet, now or after a change in prices.
- *OpenZeppelin's `Address.sendValue`.* The same call, but it copies what the recipient returns.
- *Leave `receive` open during payouts for `getUntrackedFunds()`.* The proofs would still hold, since that ether is only counted when the program asks. But ether sent back in the last step would be lost, and invariant 3 would have an exception.
- *Pack `current_step` and `locked` in one slot.* One read would answer both. It changes the storage of every contract, for five of them.

## Implementation Plan

### Phase 1: Foundation
Failing Foundry tests, and the Solidity of every program saved for comparison.

### Phase 2: Core Implementation
State `5` and `receive`, then the lock for contracts that pay ether, and **last** the call. Each commit is then safe on its own.

### Phase 3: Integration
The playground, the examples that pay ether, docs, and measurements.

## Step by Step Tasks

### 1. Write the failing tests
- `examples/pay-wallets`, with each recipient above. Record how each fails today.

### 2. Close `receive` during steps in contracts with `getUntrackedFunds()`
- Add state `5`, and extend the tests of `stray-ether`.

### 3. Hold the lock in contracts that pay ether

### 4. Replace `.transfer`
- Add the function to `hs/sol/stdlib_reach.sol`, run `make expand`, and use it in `solTransfer`.
- `solTransfer` records that the program calls out in the same place that emits the call, so neither can be there without the other.

### 5. Compare the emitted Solidity of every program
- The difference must be only the payouts, the lock, the refusal in views, `receive`, and message numbers. Explain anything else.
- Check by script that every contract with a payout holds the lock in every step, and releases it on every path.

### 6. Test the programs that pay ether, and update the docs
- In the playground, pay each recipient that the tests can choose through a wallet that needs more than 2,300 gas, and through one that calls back.

### 7. Measure gas and bytecode, and run the validation commands

## Testing Strategy

### Unit Tests
The script of step 5, over every program.

### Integration Tests
- **Recipients:** does nothing, writes to storage, refuses, returns a megabyte, never stops, sends the money back, calls the contract, reads its views.
- **Re-entry** into the same function, another function and a numbered step, from the first of two payouts, the second, and the payout that ends the program.
- **After each attack** the contract still works, and can be used to its end.
- `getUntrackedFunds()`: 2,300 gas is enough until the end, and no ether is taken during a payout, during a remote call without a bill, or after the end.
- `stray-ether`, `token-safety`, `pq-authority-account` and the other Foundry suites pass.

### Negative Cases
Each is made in a scratch build, and a test must fail:
- the lock is not held; not checked; not released; released before the last payout
- a failed payment is ignored; `.transfer` is put back
- views ignore the lock
- `receive` is open in state `2`; in state `3`; after the end; the program ends in state `1`

### Edge Cases
- A payment of 0, to an account that refuses.
- A payment in the constructor.
- A payout, a token transfer and a remote call in one step.
- The same recipient paid twice in one step.
- A recipient that is a Reach contract with `getUntrackedFunds()`.

## Acceptance Criteria

1. A wallet whose `receive` needs more than 2,300 gas is paid. It is refused by the old compiler.
2. A recipient that re-enters the same function, another function or a view gains nothing.
3. Without the lock, those tests fail.
4. A failed payment reverts the step, with every other payment in it.
5. A recipient that returns a megabyte costs the caller no memory for it.
6. `receive` is closed during a payout in every contract, including those with `getUntrackedFunds()`.
7. A contract with `getUntrackedFunds()` still takes a send with 2,300 gas until the program ends.
8. Every existing program has the same theorems, TEAL and functions, and its Solidity differs only as step 5 allows.
9. Each negative case above is caught.
10. `pq-authority-account` still fits the size limit.
11. The change in gas and bytecode is reported.
12. The guides no longer say that payouts forward 2,300 gas, and say what still blocks a payment.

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

A person must also read the emitted Solidity of a program with payouts, one with payouts and remote calls, and one with `getUntrackedFunds()`.

## Work Breakdown

**Complexity**: M — 7 steps, one new example, two High-risk files plus docs, no migration of deployed contracts and no external integration.
**Recommended tickets**: 1.
The lock must not ship after the call, and the task asks for one pull request for each item.

| # | Title | Type | Scope | Domain | Priority | Depends On | AC |
|---|---|---|---|---|---|---|---|
| 1 | Pay smart-contract wallets safely | feature | Steps 1 to 7 | solidity | 1 | #116 | 1 to 12 |

## Decisions needed

1. **Forward all gas, or set a limit?** I recommend all. A recipient can then waste the gas of whoever runs the step, but any limit excludes some wallets.
2. **Close `receive` during payouts for `getUntrackedFunds()` programs too, with the new "ended" state?** I recommend yes. It costs 40 gas for each plain send, and leaves 62 to 74 of the 2,300 to spare.
3. **Which programs get new Foundry tests?** Your validation list names tokens, remote calls and `getUntrackedFunds()`, and 91 more programs in `examples/` pay ether. I recommend the new example, the playground, `stray-ether`, `verified-bank`, `verified-escrow-deadline` and `verified-secured-loan`, and comparing the Solidity of the rest, which use the same function.
