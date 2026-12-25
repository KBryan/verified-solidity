# Feature: an ERC-20 vault in Verum

Status on 2026-12-25: **awaiting approval**. No example or compiler code is written in this branch.
This is item 6 of the plan to close the gaps in Verum.

## Feature Description

A new playground level, `examples/verum/13-token-vault`.
Anyone can deposit one ERC-20 token, and withdraw what they have in the vault.
It is the first Verum example that uses a token, and the first that proves something about the sum of a `Map`.

## User Story

As someone learning Verum
I want to see a vault whose accounts are proved to add up to what it holds
So that I can write one without trusting a comment that says so

## The question: can the sum be proved?

**Yes, with no change to the language or the verifier's features.** The guide says that the verifier cannot sum a `Map`. That is true of `Map.sum`, and not of every sum.

**Minimal failing program**: any loop with `.invariant(saved.sum() == total)`. It fails with `add overflow`.

**Cause**: the verifier can follow a reduction through each write. It cannot show that the additions *inside* `sum()` do not overflow, because it takes them for arbitrary entries.

**Way around it**: an addition that cannot overflow, because it stops at `UInt.max`:

```verum
fn addUp(a, b) = if b <= UInt.max and a <= UInt.max - b { a + b } else { UInt.max }

invariant Map.reduce(saved, 0, addUp) == total, "the accounts add up to the vault"
invariant total < UInt.max, "the sum is exact"
```

The second line matters. Below `UInt.max` the result is the true sum. At `UInt.max` it could hide a larger one.
None of this is in the emitted contract: invariants cost no gas.

So there is no `enforce` that hides a gap, and no separate spec for summing. A `Map.sum` that verifies would be more pleasant; it could be a small library change later.

### It must wait for a verifier fix

While testing this I found that **the verifier can prove false claims**: it accepts a vault that lets anyone withdraw everything, and the invariant above is one of the claims that it "proves".
[`verifier-branch-soundness.md`](verifier-branch-soundness.md), on the local branch `fix/verifier-branch-soundness`, has the cause and a fix.
The measurements below use a scratch build with that fix. The vault should be merged after it.

## The contract

```verum
api Saver by rule {
  deposit: (UInt) -> UInt
  withdraw: (UInt) -> UInt
}
view Vault { balanceOf: (Address) -> UInt }
events Log { deposited(Address, UInt), withdrew(Address, UInt) }
```

- `Deployer` publishes the token, and has no other power.
- `deposit(amount)`, `allowing true`: `amount > 0`, and `amount < UInt.max - total`. Takes the tokens and credits the caller. Returns the caller's balance.
- `withdraw(amount)`, `allowing amount <= balanceOf(this)`: debits the caller, then pays the caller. Returns what is left.
- The vault never ends. There is no owner, no fee, no pause and no interest, so nobody can take or freeze someone else's tokens.

Three invariants: the balance of the token is `total` and there is no ether; the accounts add up to `total`; `total < UInt.max`.

I wrote this as a prototype. It verifies with 267 theorems, and works in Foundry with a plain ERC-20.
A withdrawal costs about 113,000 gas and a first deposit about 185,000, in one run each.

## Contract

**Risk**: R1 for the repository, as it is an example. People will copy it, so it is reviewed as if it held money.

**Invariants**

1. The accounts add up to `total`, and `total` is what the program knows the vault to hold. Proved.
2. Nobody withdraws more than they put in. Follows from the debit and the `allowing` rule; tested.
3. A withdrawal by one account does not change another's. Tested.
4. Whoever has a balance can always withdraw it, whatever the others do, if the token pays. Tested, not proved.

**Refusals**: a deposit of 0; a deposit that would reach `UInt.max`; a withdrawal above the caller's balance; ether with any call; a call back from the token.

**Failure behaviour**: if the token refuses, the whole step reverts and no account changes.

**Not covered, and said in the README**

- Tokens that take a fee or rebase. The verifier assumes that a token moves what it is asked to, and `verify.json` lists its assumption about the balance.
- Tokens sent straight to the vault belong to nobody and stay there.
- An account that loses its key, or that the token blocks, loses only its own balance.
- The verifier cannot see *whose* account is credited or *who* is paid, as the next section shows.

**Only Ethereum.** Like the rest of the playground it is compiled for `ETH`: ERC-20 is an Ethereum standard, and the behavioural tests run on the EVM. The verifier's part is the same for `ALGO`.

## Who catches which mistake

Measured with the prototype. "Verifier" means that it does not compile.

| Mistake | Caught by |
|---|---|
| **`withdraw` never debits** | **verifier**: "the accounts add up to the vault" |
| `deposit` never credits | verifier, the same |
| Another account is debited | verifier, the same |
| Anyone may withdraw up to the total, and is debited what they have | verifier, the same. **Not caught on `main` today** |
| The `allowing` rule is removed | verifier: "sub wraparound" |
| The cap is removed, or allows `UInt.max` | verifier: "the sum is exact" |
| `total` counts one less than was paid | verifier: both balance invariants |
| The invariant about the sum is removed | verifier: the withdrawal can no longer be proved safe |
| `total < UInt.max` is removed | verifier. **Not caught on `main` today** |
| **The payout goes to the deployer** | **tests only** |
| **The deposit is credited to the deployer** | **tests only** |
| The check that a deposit is not 0 is removed | tests only |

The two in bold at the end are why a proof that the sum is right is not a proof that the vault is.

## Files

- `examples/verum/13-token-vault/index.verum`, and three rejected variants, each with one mistake:
  - `rejected-no-debit.verum`
  - `rejected-withdraw-all.verum`: the fourth row above
  - `rejected-no-cap.verum`
- `examples/verum/foundry-test`: `Reference.sol` (a vault written by hand), and additions to `Differential`, `Authority`, `Liveness`, `Balance`, `Benchmark` and `Playground`; entries in `guards.json`.
- `scripts/check-verum-playground.sh`: no stuck-money warning is expected.
- Docs: `examples/verum/README.md`; the section "every entry, but not the sum" in `guide/verified-solidity-programming`, and `guide/verified-solidity-examples`, which say that a sum cannot be proved; `research/verum` (capability matrix, requirements and evaluation); changelog.

No compiler, grammar, parser or editor change.

## Tests

- **Differential**: random deposits and withdrawals by several accounts, on the vault and on `Reference.sol`. Acceptance, return values, token balances and `balanceOf` must agree.
- **Sum**: after each random step, the balances of all accounts add up to what the vault holds.
- **Authority**: a stranger, and the deployer, cannot withdraw another's tokens.
- **Liveness**: each account can withdraw everything after any sequence, in any order, and if another account is blocked by the token.
- **Tokens**: one that returns nothing, one that returns `false`, and one that calls back.
- **Limits**: a fee-on-transfer token leaves the last account short; tokens sent directly stay. Both are `test_known_limit_*`.
- **Mutants**: every row of the table above is run. The three that only tests catch must fail a named test.

## Alternatives rejected

- **`enforce` the sum**, as `examples/verified-bank` does. It stops the overdraft at run time, but a vault that is wrong then locks money instead of not compiling.
- **`Map.sum()`**: does not verify, as above.
- **Teach the verifier that a sum equal to `total` cannot overflow.** Not needed, and a change to the High-risk verifier for one example.
- **ERC-4626 shares and interest.** Division and rounding would hide the one thing that this level teaches.
- **An owner who can pause or rescue tokens.** It would add the kind of power that the stuck-money warning and the authority tests exist to find.

## Acceptance Criteria

1. The vault verifies with the three invariants, no `enforce`, and no `assume`.
2. The vault that never debits is refused by the verifier, and the README says so.
3. Every row of the table is reproduced by a script or a test in CI.
4. The differential, authority and liveness tests pass, and each of the three "tests only" mistakes fails one.
5. The docs no longer say that a sum cannot be proved. They show how, and why the cap is needed.
6. All commands under "Validation for each PR" pass.

## Work Breakdown

**Complexity**: M. One example with its tests and docs, no compiler change.
**Recommended tickets**: 1, after the verifier fix.

## Decisions needed

1. **Wait for the verifier fix?** I recommend yes.
2. **Move `verified-bank` to the same proof?** I recommend a separate small PR. It would replace two `enforce`s with invariants, and it is not part of this item.
3. **Put `addUp` in the standard library?** I recommend no, not yet. Written out, it shows the reader why the cap is needed.
