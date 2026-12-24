# Feature: safe token transfers

Status on 2026-12-24: **waiting for approval**. No compiler code has been written.
[Decisions](#decisions-needed) lists what needs an answer.
This is item 3 of the plan to close the gaps in Verum. It changes `.rsh` and `.verum` contracts alike.
It needs item 2 ([#113](https://github.com/KBryan/verified-solidity/pull/113)), which gave `locked` its states, and this branch starts from it.

## Feature Description

While a step runs, nobody can call the contract again, whatever the tokens that it uses do.
Tokens that return nothing, such as USDT on Ethereum, work.

## User Story

As the author of a contract that holds tokens
I want its proofs to hold when a token calls other contracts
So that a contract proved to pay three claims never pays nine

## Problem Statement

The verifier reasons about one step at a time, and assumes that nothing else happens during it.
The contract saves its state at the end of a step. A token that calls its sender or recipient, as ERC-777 does, lets them call the contract before that, while it still has the old state.
`locked` is set only around remote calls.

Reproduced in Foundry with the compiler of #113.
This program (shortened) holds 20 tokens, and verifies:

```reach
const [claims, held] = parallelReduce([0, 20])
  .invariant(balance() == 0 && balance(tok) == held && claims <= 3)
  .while(claims < 3)
  .paySpec([tok])
  .api_(A.claim, () => [[0, [0, tok]], (k) => {
    transfer(1, tok).to(this);
    k(null);
    return [claims + 1, held - 1];
  }])
```

| Attack | Result today |
|---|---|
| The recipient of a claim claims again | **9 claims in one call** (the test stops there), and 9 more in the next |
| The same, between two transfers of one step | 10 tokens for one claim that should pay 2 |
| A depositor deposits again from the token's sender hook | 9 tokens arrive, and the program records 1 |
| The recipient reads the view `claims()` during the transfer | gets the old number |
| `new Contract(...)`, whose constructor calls back | **9 payments in one call**, where 3 are proved to be the most |

| Token | Result today |
|---|---|
| Returns nothing | every transfer reverts, so tokens that arrive by other means are stuck |
| Returns `false` | reverts, as it should |
| Address without code | reverts, as it should |

The programming guide documents the first problem ("a contract proved to allow at most three claims paid out eight"), and the second.

## Solution Statement

### Hold the lock for the whole step

A step sets `locked` where it checks it, before anything else, and releases it after the state is saved.
Remote calls, which set `locked` themselves today, mark the call and then go back to "held".

| `locked` | Meaning | Entry points | Views | `receive` |
|---|---|---|---|---|
| `0`, `1` | open; never used, and used | run | run | closed |
| `2` | held: a step is running | refuse | **refuse** | closed |
| `3` | held, during a remote call | refuse | run, as today | closed |
| `4` | held, during a remote call that may send ETH back | refuse | run, as today | open |

`receive` of a program with `getUntrackedFunds()` does not read `locked`, as item 2 explains.

- **Why `1` after use, and not `0`:** changing a storage slot from zero costs 20,000 gas, and from another value 2,900.
- **Which contracts:** those that use a token, make a remote call or use `new Contract`: 93 of the 631 that I compiled. In these, every step holds the lock, even a step that makes no call. In the others, nothing is ever called, and only the check changes, from `locked == 0` to `locked < 2`.
- **Item 4** can add ETH payouts to that list. The lock is already held across every payout, until all state is saved.

### Views refuse while the lock is held

During a transfer, a view would show state from before the step, or a mixture, because a `Map` is written at once and the rest at the end.
Another contract that trusts the view, such as a lender that reads a share price, could then be cheated.
So views revert in state `2`, and so do `_reachCurrentState()` and `_reachCurrentTime()`, which show the same state.
`_reachCreationTime()` never changes, so it stays.

They still run during a **remote call**, as they do today.
`pq-authority-account` shows why: it is a smart account whose raw call may go to an exchange that asks the account, through its view `isValidSignature`, whether it signed an order. Refusing would break that.
A remote call is written by the author, who can order the program around it. A token's hook is not visible in the program.

Frontends read views between transactions, when the lock is never held.

### Accept tokens that return nothing

`transferFrom`, `transfer` and `approve` succeed if the call succeeded, and either:

- it returned nothing, and the address has code
- it returned `true`

Everything else reverts. A call to an address without code succeeds in the EVM and returns nothing, which is why the code is checked.
The functions of Reach's own token, `burn` and `destroy`, do not change.

### The constructor

A contract has no code while its constructor runs, so a call to it then does nothing, and it cannot be re-entered.
The first step still sets and releases the lock, like any other.
I tested a constructor that transfers a token to a contract that calls back: the call has no effect, and the next step works.

## Measurements

I edited emitted Solidity by hand, in three ways, and tested each with `solc` 0.8.26 for `paris`, each call in its own transaction:

- **A**: `0` and `1` around each token call
- **B**: the same, with a value other than zero for "open"
- **C**: hold for the whole step, as proposed

All three stop every attack above. Their costs differ:

| Gas | Today | A | B | **C** |
|---|---|---|---|---|
| Deposit | 89,675 | 110,103 | 93,012 | **92,975** |
| Claim | 108,522 | 149,363 | 115,178 | **111,877** |
| Two transfers in one step | 100,598 | 161,852 | 110,573 | **103,999** |
| Deployment | 1,660,420 | 1,693,632 | 1,695,247 | **1,723,435** |
| Remote call without a bill | 73,398 | | | **56,773** |
| Remote call that sends ETH back | 86,272 | | | **69,647** |
| Two remote calls in one step | 108,537 | | | **72,018** |

A step that uses tokens costs about 3,300 gas more, however many transfers it makes.
A step with remote calls becomes **cheaper**, by 16,600 for one call and 36,500 for two.

| Runtime bytecode, in bytes | Today | C |
|---|---|---|
| The program above | 6,590 | 6,786 |
| `stray-ether`, with six remote calls | 6,605 | 6,877 |
| `pq-authority-account` | 24,211 | 24,254, which is 322 below the limit |

The last one was measured without the refusal in views, which it does not need: it never uses a token or `new`, so no other code runs in state `2`.
Its 17 Foundry tests pass with the edit.

## Existing programs affected

Of 631 contracts:

| Change | Contracts | Programs |
|---|---|---|
| Uses tokens | 56 | `ERC20`, `abstract-tok`, `algoTxnOrder`, `api-full`, `atomic-swap`, `atomic-swap-auction`, `clawback`, `donation-balancesOf`, `dyn-tok-1`, `dyn-tok-2`, `getUntrackedFunds3`, `mint-basic`, `nft-auction-api`, `nft-pawn-shop-api`, `nft-pawn-shop-participants`, `nft-stake-simple`, `point-of-sale`, `remote`, `remote-rsh`, `secured-loan`, `sha256-rawcall`, `simple-nft-auction`, `strict-pay`, `ticket-sales`, `token-accepted`, `token-decimals`, `verified-atomic-swap`, `verified-secured-loan`, `view-diff`, `weird-swap`, and 22 in `hs/t/y` |
| Makes remote calls | 48 | `ERC721`, `ERC721TokenReceiver`, `algo-incompatible-warnings`, `algo-remote-accounts`, `algo-remote-raw`, `algoTxnOrder`, `api-multiple-calls`, `api-overload`, `core-1452`, `ctc-reach-app`, `erc1155-companion`, `erc8001-atomic-swap`, `getCompanion`, `locking`, `log-attack1`, `log-attack1j`, `log-attack2`, `new-contract1`, `p2215`, `pq-authority-account`, `remote`, `remote-api`, `remote-rsh`, `sha256-rawcall`, `strict-pay`, `uint256`, `verified-erc721`, `verified-solidity-interop`, the `block_reward` port in `research/verum/evidence/smartbugs`, and 12 in `hs/t/y` |
| Uses `new Contract` | 12 | `ctc-reach-app`, `erc1155-companion`, `erc8001-atomic-swap`, `new-contract1`, `verified-solidity-interop`, three `sol_companion*` in `hs/t/y` |
| Holds the lock (any of these) | 93 | |
| Views refuse while it is held | 13 | `api-full`, `dyn-tok-2`, `nft-auction-api`, `nft-stake-simple`, `point-of-sale`, `remote-rsh`, `sha256-rawcall`, `verified-atomic-swap`, `verified-secured-loan`, `view-diff`, and three in `hs/t/y` |

No Verum playground program uses tokens or `new`.

**Behaviour that changes for users**

- A recipient that calls the contract when it receives a token is refused. If it does not handle that, the transfer reverts, and it must call later instead.
- A contract made with `new` cannot call its maker from its constructor.
- A contract that reads a view during a token transfer is refused.
- Contracts that are already deployed do not change.

## Relevant Files

- `hs/src/Reach/Connector/ETH_Solidity.hs`: `CLEmitPublish` (check and hold), `CL_Halt` (release), `DLE_Remote`, `DLE_ContractNew`, `ExtX` (views), `solProg` (which contracts hold, the two getters), `solReceive`. **High risk.**
- `hs/sol/stdlib_reach.sol`: `tokenTransferFrom`, `tokenTransfer`, `tokenApprove`. **High risk.** `hs/sol/stdlib.sol` is generated from it.
- `docs/src/guide/verified-solidity-programming/index.md` ("Choose tokens carefully", the review checklist), `docs/src/guide/verum-guarantees/index.md`, `docs/src/guide/verified-solidity-examples/index.md`, `docs/src/rsh/compute/index.md` (views), `docs/src/rsh/consensus/index.md` (remote calls), `docs/src/networks/index.md`, `docs/src/changelog/index.md`.
- `research/verum/capability-matrix.md`, `research/verum/compiler-correctness.md`.

The grammar, the parsers and the editor do not change.

### New Files

- `examples/token-safety/`: the program above, one with `new`, and one that pays a token from its constructor, with Foundry tests and a token whose behaviour can be chosen.
- `examples/verified-atomic-swap/foundry-test/` and `examples/verified-secured-loan/foundry-test/`.

## Contract

**Risk**: R3.
If the lock has a gap, a proved contract can be drained. If it is not released, the contract can never be used again, and its money is lost.

**Invariants**:

1. No entry point runs while another step of the same contract is unfinished.
2. `locked` is less than `2` between transactions. Every step that succeeds releases it, and one that reverts leaves it as it was.
3. No code outside the contract runs in state `2`, except in a call that the contract makes to a token, to a constructor, or to pay ETH.
4. `receive` is open only in state `4`, or for `getUntrackedFunds()`.
5. No view returns state while the lock is in state `2`.
6. A token operation succeeds only if the call succeeded, the address has code, and the token did not return `false`.
7. What the verifier is told does not change: no `assume` is added, and `hs/src/Reach/Verify/` and `hs/smt2/` are not touched.
8. A program's functions, theorems and TEAL are the same as before.

**Refusals**:

| Call | When |
|---|---|
| Any entry point | while a step runs |
| A view, `_reachCurrentState()`, `_reachCurrentTime()` | while a token, or a constructor made with `new`, is called |
| A token that returns `false`, or data that is not a `bool` | always, as today |
| An address without code used as a token | always, as today |

**Failure behaviour**:

- A refused re-entry reverts the inner call. The token or the recipient decides whether that reverts the whole step.
- If the step reverts, `locked` is restored with the rest of the state.

**What this does not cover**:

- **Tokens that take a fee on transfer, or rebase, stay unsupported.** The contract would record more than it has. The guarantees page will say so.
- A token can still lie: return `true` and move nothing, or change balances later.
- A recipient, or a token that lets its owner block accounts, can still stop a step by refusing.
- A view read during a remote call shows state from before the step, as today. The docs will say so.
- Two contracts that trust each other's state: the lock covers one contract.

**ETH and ALGO**: ETH only.
On Algorand a token is an asset of the ledger, whose transfer runs no code, and the AVM refuses a call to an application that is already being called.
Asset transfers have no return value there.

**Simpler alternatives rejected**:

- *Lock around each token call (A and B).* Stops the same attacks, and costs about 3,300 gas for each call instead of each step. It also depends on finding every place that calls out, and item 4 would have to add more.
- *Save the state before the transfers.* The usual advice, but a step may read balances and call others in the order that the program gives, and the verifier proves that order.
- *Hold only in steps that make a call.* Saves 3,300 gas in the others. It needs an analysis of which steps can reach a call, and a mistake there is a hole.
- *Transient storage.* Cheaper, but it needs the `cancun` EVM, and we target `paris`.
- *OpenZeppelin's `ReentrancyGuard` and `SafeERC20`.* The same ideas. The guard has no states for `receive` and views, and `SafeERC20` would bring in more code than the lines it replaces.
- *Measure the balance before and after each transfer.* Would notice fees. It costs two more calls for each transfer, does not help with rebasing, and the program's own accounting would still be wrong.
- *Leave views alone, and document it.* The author of the contract that is cheated is not the one who reads our docs.

## Implementation Plan

### Phase 1: Foundation
Failing Foundry tests, and the Solidity of every program saved for comparison.

### Phase 2: Core Implementation
The token functions, then the lock, then the views.

### Phase 3: Integration
Tests for the two verified token examples, docs, and measurements.

## Step by Step Tasks

### 1. Write the failing tests
- `examples/token-safety` with every attack and token above. Record how each fails today.

### 2. Accept tokens that return nothing
- Change `hs/sol/stdlib_reach.sol`, and run `make expand`.

### 3. Hold the lock for the whole step
- Give `locked` its states, hold in `CLEmitPublish`, and release in `CL_Halt` for every step that changes state.

### 4. Refuse views while it is held
- Only in contracts that use tokens or `new`.

### 5. Compare the emitted Solidity of every program
- The difference must be only the values of `locked`, the refusal in views, the three token functions and message numbers. Explain anything else.
- Check by script that each step that holds the lock releases it on every path.

### 6. Test the verified token examples, and update the docs

### 7. Measure gas and bytecode, and run the validation commands

## Testing Strategy

### Unit Tests
The script of step 5, over every program.

### Integration Tests
- **Tokens:** standard, returns nothing, returns `false`, returns other data, no code, calls its sender, calls its recipient. Each on the way in and out.
- **Re-entry** from the hooks, into the same function, another function, a numbered step and a view: refused, and nobody gains.
- **After each attack** the contract still works, and can be used to its end.
- `verified-atomic-swap` and `verified-secured-loan`: a complete run and the timeouts, with a standard token, one that returns nothing, and one with hooks.
- Remote calls: `examples/stray-ether` and the other Foundry suites pass unchanged. A view can be read during a remote call.

### Negative Cases
Each is made in a scratch build, and a test must fail:
- the lock is not held; not released; released before the last transfer; not checked in one entry point
- a remote call goes back to "open" instead of "held"
- views ignore the lock; views also refuse during a remote call
- an empty return is accepted without code; `false` is accepted

### Edge Cases
- Several transfers in one step, to different recipients, and of different tokens.
- A token transfer before and after a remote call in one step.
- A payout in the last step, which ends the program.
- A transfer of 0, which still calls the token.
- `burn` and `destroy` of Reach's own token.

## Acceptance Criteria

1. Foundry tests cover a standard token, one that returns nothing, one that returns `false`, an address without code, and one that calls its recipient.
2. The last one reproduces more claims than were proved on the old compiler, and is refused on the new one.
3. Re-entry is refused on the way in and out, between several transfers, during a payout in the last step, and from a constructor made with `new`.
4. No view can be read during a token transfer.
5. After any of these the contract can still be used to its end.
6. A `false` return, and an empty return from an address without code, still revert.
7. The guarantees page says that fee-on-transfer and rebasing tokens are unsupported.
8. Every existing program has the same theorems, TEAL and functions, and its Solidity differs only as step 5 allows.
9. Each negative case above is caught.
10. `pq-authority-account` still fits the size limit.
11. The change in gas and bytecode is reported.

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

A person must also read the emitted Solidity of a program with tokens, one with remote calls and one with both.

## Work Breakdown

**Complexity**: M — 7 steps, three new test folders, two High-risk files plus docs, no migration of deployed contracts and no external integration.
**Recommended tickets**: 1.
The token functions could ship alone, but the task asks for one pull request for each item, and accepting more tokens before the lock exists would widen the hole.

| # | Title | Type | Scope | Domain | Priority | Depends On | AC |
|---|---|---|---|---|---|---|---|
| 1 | Make token transfers safe | feature | Steps 1 to 7 | solidity | 1 | #113 | 1 to 11 |

## Decisions needed

1. **May views still be read during a remote call?** I recommend yes, as today. Refusing would be safer against stale state, and would break smart accounts such as `pq-authority-account`.
2. **Should `new Contract` be covered too?** You asked about tokens. I recommend yes: it is the same hole, I reproduced it, and holding the lock for the whole step closes it without more code.
3. **Which token examples get Foundry tests now?** Your validation list asks for every example that uses tokens, and 30 in `examples/` do. I recommend the new example and the two verified ones, and comparing the Solidity of the rest, which use the same three functions.
