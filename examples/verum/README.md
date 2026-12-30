# Verum playground

Fourteen small contracts, each adding one idea, and a merchant treasury that is used to test the write, reject, repair cycle with AI agents.
Each directory has:

- `index.verum`, a complete program that verifies;
- `rejected-*.verum`, a program for the same purpose with one plausible mistake, often shortened to what the mistake needs.
  Its `// expect:` line names the `category` of the compiler's first diagnostic;
- `*.txt`, the compiler's output, checked by the golden tests.

`foundry-test/` has behavioural tests, which run the emitted Solidity on a simulated EVM.
`foundry-test/operations.verum` uses the parts of the language that no level does.
They check what the proofs do not: who is paid, who is refused, and what a caller sees.
They also compare each contract with one written by hand in Solidity (`Reference.sol`), on random sequences of calls.
`05-coin-toss/index.test.verum` has tests of the coin toss in Verum, which `reachc --test` runs.
[The evaluation](../../research/verum/evaluation/README.md) has the requirements, results and findings for every level.

## Running it

With `reachc`, `z3`, `solc` and (for the behavioural tests) `forge` installed:

```bash
scripts/check-verum-playground.sh          # everything below, for every level
scripts/check-verum-differential.sh        # compare each contract with an interpreter of the source
scripts/check-verum-guards.py              # remove each guard, and make other mistakes: something must notice
scripts/reach-sol -o out examples/verum/08-escrow/index.verum
scripts/reach-sol -o out --diagnostics out.json examples/verum/08-escrow/rejected-stuck-funds.verum
```

The last command exits with status 1, emits no Solidity, and explains why in `out.json`.
[Compiler diagnostics](../../docs/src/guide/compiler-diagnostics/index.md) describes that file.

`07-merchant-shop/index.mjs` is a JavaScript frontend for the shop, which calls its API, reads its view and its event; [Frontends for Verum programs](../../docs/src/guide/verum-frontend/index.md) explains it and how to run it.

Every program here also gets the proofs that Verum always requires: arithmetic cannot overflow, wrap or divide by zero; no transfer exceeds the balance; and no funds are left when the program ends.
"Proved" below lists what a level adds.

## Deploying to a testnet

`scripts/verum-testnet.sh` verifies a program, deploys it to Base Sepolia, and checks that the code on chain is the code it built.
It needs `forge` and `cast`, and an account that holds only test funds.

| Variable | Meaning |
|---|---|
| `AA_DEPLOYER_KEY` | The account's private key |
| `AA_SEPOLIA_RPC_URL` | RPC of Ethereum Sepolia, not Base; only `fund` uses it |
| `BASE_SEPOLIA_RPC_URL` | RPC of Base Sepolia; `https://sepolia.base.org` if unset |
| `ETHERSCAN_API_KEY` | An Etherscan API key; only `verify --broadcast` uses it |

They are read from the environment, or else from `.env` in the repository root, which git ignores.

```bash
scripts/verum-testnet.sh fund                                          # bridge 0.01 ETH from Ethereum Sepolia
scripts/verum-testnet.sh deploy examples/verum/01-hello/index.verum
scripts/verum-testnet.sh verify examples/verum/01-hello/index.verum ADDRESS
scripts/verum-testnet.sh wave ADDRESS                                  # Hello only
```

Each command only simulates its transaction, and sends nothing, unless you add `--broadcast`.

`verify` checks that a contract runs the code that a program builds, and needs no private key for it.
With `--broadcast` it also publishes the generated Solidity on Basescan, which cannot be undone.
Basescan's badge means that the source matches the code; it says nothing about the proofs.

Hello answers one wave and then ends, after which its greeting can no longer be read.
To see the greeting, read it before you wave:

```bash
cast call ADDRESS 'Hello_greeting()(bytes12)' --rpc-url https://sepolia.base.org | cast to-ascii
```

`deploy` accepts programs that publish nothing when they are deployed, because it cannot guess the values.
`scripts/check-verum-testnet.sh` tests the command on local chains.

## Levels

| Level | What it does | New idea | Proved | Rejected variant | Behavioural tests |
|---|---|---|---|---|---|
| [01-hello](01-hello/index.verum) | Shows a greeting and answers one wave | `protocol`, `view`, `api`, `call` | nothing further | `rejected-type`: a view declared as a number is given text (`invalid_program`) | the greeting is readable; only the first wave is answered |
| [02-calculator](02-calculator/index.verum) | Averages and divides | functions, compile-time `assert`, `check` | `average` never overflows, for any two numbers | `rejected-average`: `(a + b) / 2` (`arithmetic_overflow`) | fuzzed averages; dividing by zero is refused |
| [03-health](03-health/index.verum) | A health bar that takes hits and potions | refinement types, `reduce`, invariants | health is always between 0 and 100 | `rejected-overheal`: 90 + 50 (`refinement_violation`) | fuzzed hits and potions stay in range |
| [04-inventory](04-inventory/index.verum) | Each player holds one item and can use it | data types, exhaustive `match`, `Map` | every kind of item is handled | `rejected-missing-case`: forgets the sword (`invalid_program`) | using each kind of item |
| [05-coin-toss](05-coin-toss/index.verum) | A fair toss for a stake | commitments, `unknowable`, deadlines | Bob cannot know the toss when he guesses | `rejected-early-reveal`: Alice publishes the toss first (`information_leak`) | the winner takes both stakes; a silent Alice forfeits |
| [06-rock-paper-scissors](06-rock-paper-scissors/index.verum) | One round for a stake | secrets with a richer outcome | Bob cannot know Alice's hand | `rejected-draw`: a draw forgets Bob (`funds_left_in_contract`) | all nine outcomes; a fourth hand is refused |
| [07-merchant-shop](07-merchant-shop/index.verum) | Sells a limited stock at a fixed price | `loop`, `events`, payment that depends on an argument | never sells more than the stock; never holds money | `rejected-oversell`: no stock check (`arithmetic_underflow`) | sells the stock and no more |
| [08-escrow](08-escrow/index.verum) | The buyer pays the seller before a deadline, or recovers the deposit | choosing a payee, `closeTo` | the deposit always leaves the contract when it ends | `rejected-stuck-funds`: ends without a refund (`funds_left_in_contract`) | payment, refusal and the deadline |
| [09-auction](09-auction/index.verum) | The highest bid wins; losing bids are returned at once | a `reduce` with a time limit | the contract holds exactly the highest bid | `rejected-keeps-losing-bid`: no refund (`invariant_not_preserved`) | the highest bid wins; a known limit, below |
| [10-multisig-treasury](10-multisig-treasury/index.verum) | One owner proposes a numbered payment and another approves it by number, payee and amount | `Maybe` state, `enforce`, `assert` for authorisation | two different owners agreed to every payment, and to its payee and amount | `rejected-one-owner`: approving one's own proposal (`assertion`) | one owner is not enough |
| [11-village-granary](11-village-granary/index.verum) | Members share what is there equally | a `Map` keyed by account, and a count of its entries | the granary holds exactly what is recorded; `hungry` counts who is waiting, so nothing is divided by 0 | `rejected-no-members`: divides by a count that may be 0 (`division_by_zero`) | one ration for each member |
| [12-agent-coordination](12-agent-coordination/index.verum) | Propose, accept, ready, execute, in the shape of ERC-8001 | a state machine as a data type | nobody is paid unless both workers accepted | `rejected-early-execute`: runs before acceptance (`invariant_not_preserved`) | the full path, cancelling, and expiry |
| [13-token-vault](13-token-vault/index.verum) | Keeps an ERC-20 token for anyone, who can withdraw what they put in | a token, and the sum of a `Map` | the accounts add up to what the vault holds | `rejected-no-debit`: a withdrawal is not debited; `rejected-withdraw-all`: anyone can take everything; `rejected-no-cap`: the sum might not be exact (all `invariant_not_preserved`) | everyone gets back what they put in, in any order; five kinds of token |
| [14-pull-auction](14-pull-auction/index.verum) | Level 09 again, but losing bids are recorded and collected, and anyone can close | pull payments, `delete`, a time checked with `enforce` | the contract holds the highest bid and what it owes, and what it owes adds up | `rejected-forgets-the-loser`: a losing bid is not recorded; `rejected-collects-twice`: what is collected stays owed (both `invariant_not_preserved`) | everyone gets their losing bids in any order; an absent seller, or one or a bidder who refuses money, blocks nobody else |

Level 12 follows the shape of ERC-8001 only.
It does not implement that standard's interface or signatures, and makes no claim of conformance.

### What the vault's proof does not say

In level 13 the verifier proves that the accounts add up to what the vault holds.
So it refuses a vault that forgets to debit a withdrawal, which would let one account take everything.
But the sum is the same whoever is credited, and the vault holds the same whoever is paid.
**The verifier accepts a vault that pays withdrawals to the deployer, or credits deposits to the deployer.**
Level 14 has the same proof and the same limit: it accepts an auction that owes a losing bid to the wrong bidder.
The behavioural tests catch all of these, and `foundry-test/guards.json` lists these and the other mistakes with what notices each.

`Map.sum` cannot be proved, so the program adds up with a function that stops at `UInt.max`, and keeps the total below that.
[The guide](../../docs/src/guide/verified-solidity-programming/index.md) explains why both are needed.

### Limits the tests record

In level 09, a leading bidder can be a contract that refuses its refund.
The next bid must return that money, so it fails, and the bidder wins at a low price.
The verifier accepts this program, because it proves who holds the money and not that every step can happen.
`test_known_limit_a_leader_that_refuses_refunds_blocks_bids` demonstrates it.
Level 14 is the same auction without this limit: losing bidders collect their own money.
It costs more gas for each bid, and one more call for each loser.

These are teaching examples, and each of the following is accepted by the verifier and shown by a test whose name starts with `test_known_limit`:

- **Levels 06, 09, 12 and the treasury: a recipient that refuses ether.**
  The step that pays it fails, for everyone else that step pays too.
  In a draw in level 06, both stakes are then locked.
- **Levels 08, 09 and 12: only one account can end the program after the deadline.**
  In level 09 that is the seller, so an absent seller locks the highest bid.
- **Levels 05 and 06: Alice chooses the deadlines.**
  Bob should read them before he plays, since one that is far away locks his stake while Alice is silent.
- **Level 11: the shares depend on when they are taken.**
  They are equal, up to rounding, unless someone joins or donates in between.
- **Level 13: a token that takes a fee, or that rebases, is not supported.**
  The vault then holds less than its accounts say, and whoever withdraws last is short.
- **Level 14: what nobody collects stays in the contract**, which never ends.
- **Level 13: tokens sent to the vault without a deposit belong to nobody.**
  They stay there.

Every level refuses ether that is sent without calling a function, and calls with a misspelled function name.
Ether can still be forced in, as by `selfdestruct`; it can never leave, and changes nothing that the program does.

## Merchant treasury

Anyone may pay in, and only the merchant may spend, never more than the treasury holds.

- [`index.verum`](merchant-treasury/index.verum): the valid contract.
  `api Owner by Merchant` says who may spend, and an `assert` repeats it where the money moves, so that the verifier notices if the declaration is ever loosened.
- [`rejected-overspend.verum`](merchant-treasury/rejected-overspend.verum): nothing limits the amount spent (`insufficient_balance`).
- [`corrected.verum`](merchant-treasury/corrected.verum): the previous program as an AI agent repaired it from the diagnostics.

The behavioural tests run against the valid and the corrected contract.
The recorded cycle is in [`research/verum/evidence/merchant-treasury`](../../research/verum/evidence/merchant-treasury/README.md).
