# {#guide-verified-solidity-examples} Verified Solidity examples

The examples on this page verify and compile to Solidity, and CI checks each one on every change.
[The first list](##guide-verified-solidity-examples-verum) is in [Verum](##guide-verum), the language to use for a new contract.
[The second](##guide-verified-solidity-examples-reach) is in Reach.

The repository has about 250 more, written for Reach's ordinary compile.
Most of those do not compile under `reach sol`, because `reach sol` always proves arithmetic safety and they were not written with that in mind.

If you are new to `reach sol`, start with [Getting started with verified Solidity](##guide-verified-solidity-start).
To write your own contract, read [the programming guide](##guide-verified-solidity-programming).

## {#guide-verified-solidity-examples-verum} Examples in Verum

### By what you want to write

| To write | Start from |
|---|---|
| A contract with one or two steps | `examples/verum/01-hello`, `examples/escrow-verum` |
| Functions that anyone can call, again and again | `examples/fee-splitter-verum`, `examples/verum/07-merchant-shop` |
| Rules about who may act | `examples/verum/merchant-treasury`, `examples/verum/10-multisig-treasury` |
| A limit on what one account can spend in a period | `examples/spending-limit-verum` |
| A balance for each account | `examples/verum/13-token-vault`, for an ERC-20 token |
| Payments that one recipient cannot block | `examples/verum/14-pull-auction` |
| A deadline, and what follows it | `examples/verum/08-escrow`, `examples/arbiter-escrow-verum` |
| A race between two parties, and steps for the winner | `examples/sale-verum` |
| A secret that is revealed later | `examples/verum/05-coin-toss`, `examples/rps-verum` |
| States and decisions as data types | `examples/verum/04-inventory`, `examples/verum/12-agent-coordination` |
| A count of entries that a proof relies on | `examples/verum/11-village-granary` |
| Functions shared by several programs | `examples/sale-verum`, which imports `terms.verum` |
| A call to another contract | `examples/price-feed-verum` |
| A function that a standard names, such as ERC-1271 | `examples/erc1271-verum` |
| P-256 signatures, or opcodes that solc does not have | `examples/evm-features-verum` |

### The playground

`examples/verum` has fourteen small contracts, each adding one idea, and a merchant treasury.
Each has a `rejected-*.verum` beside it: the same contract with a plausible mistake, which the compiler refuses.
Its [README](@{REPO}/tree/main/examples/verum#readme) says what each one proves, and which limits its tests found.

### Larger programs

+ `examples/escrow-verum`: the one-shot escrow from the getting-started guide; `examples/escrow-verum-algo` is the same program for Algorand.
+ `examples/arbiter-escrow-verum`: an arbiter that the seller names releases, refunds or splits a payment before a deadline, with a data type for the decision and a refinement type for the seller's share.
+ `examples/fee-splitter-verum`: forwards payments less a fee in basis points.
+ `examples/sale-verum`: a seller can withdraw an offer until a buyer pays, which is a `fork`; the buyer then keeps the item, asks for a discount or returns it before a deadline.
  The arithmetic is in a Verum library with refinement types, and a Foundry test checks who is paid.
+ `examples/price-feed-verum`: a sale at a price that another contract gives.
  A Foundry test tries feeds that ask too much, fail, answer nothing or call back.
+ `examples/spending-limit-verum`: anyone can pay into a treasury, and one account can spend from it, up to a limit in each period, until the owner closes it.
  A Foundry test compares it with a list of all payments, in random sequences.
  Its README says what the limit does not prevent.
+ `examples/erc1271-verum`: a wallet that other contracts ask, by ERC-1271, whether a message is signed.
  A Foundry test calls it through the standard's interface.
+ `examples/rps-verum`: rock, paper, scissors for a wager.
  `examples/rps-1-setup-verum` to `examples/rps-5-loop-verum` are the steps of [the tutorial](##tut-verum).
+ `examples/evm-features-verum`: pays out for a P-256 signature, and reads `CLZ`, `BLOBHASH`, beacon roots and block hashes with `Contract.evmRead`.

## {#guide-verified-solidity-examples-reach} Examples in Reach

Each directory has an `index.rsh`, a `README.md` that says what is proved, which runtime guards were added and why, and what is not proved, and a `Makefile` whose default target runs `reach sol`.

### Getting started

+ `examples/verified-escrow`: the one-shot escrow from the getting-started guide.
  A buyer deposits a price, then releases it to the seller or takes a refund.
+ `examples/verified-escrow-deadline`: the same escrow with a deadline, after which anyone can return the deposit, and a Foundry test of who is paid.
+ `examples/verified-bank`: a pool of ether with one balance per account, which are proved to add up to what it holds, and a Foundry test of the accounts.
+ `examples/verified-fee-splitter`: forwards payments less a fee in basis points.
+ `examples/verified-solidity`: a payable deposit that only the depositor can withdraw, with a Foundry deployment test.

### Tokens

+ `examples/verified-erc20`: a fixed-supply ERC-20 with ERC-165.
  Its ABI has the standard function and event names, so wallets and other contracts can use it as an ordinary ERC-20.
+ `examples/verified-erc721`: an ERC-721 with ERC-165 and the Metadata extension, minted and burned by the deployer.
  `safeTransferFrom` calls the receiver's `onERC721Received`, which is listed in `vr_assumptions`.
  Compile its Solidity with the optimizer on: without it, the contract is over the 24 KB size limit.
+ `examples/erc1155-companion`: an ERC-1155 built on OpenZeppelin's contract, deployed and driven from Reach, with a Foundry test.
  It shows the companion-contract workflow of [the interop guide](##guide-verified-solidity-interop).
  Its `Makefile` compiles with `--companion-check off`, because solc's SMTChecker cannot decide OpenZeppelin's ERC-1155, so only the Reach side is verified; its README explains this.

### Names

+ `examples/verified-name-registry`: an ENS-style registry.
  Anyone may register a free or expired 32-byte node (such as an ENS namehash) for a fee and a term; the owner can set the address it resolves to or transfer it; anyone can renew it.
  `owner(bytes32)` and `addr(bytes32)` have ENS's signatures.
  Fees go straight to a treasury, so the contract never holds funds.

### Games

+ `examples/verified-rps`: rock, paper, scissors for a wager, with commit and reveal, replays on a draw, and a forfeit for a player who misses a deadline.
+ `examples/verified-tictactoe`: tic-tac-toe for a wager, with a commit-and-reveal coin flip for the first move and a forfeit for a player who stops moving.

Both use `Participant`s, so their ABIs have only generated function names; they are meant to be played through a frontend rather than called from Solidity tooling.

### DeFi

+ `examples/verified-atomic-swap`: a maker deposits one token and names a taker, who swaps it for another token before a deadline; after the deadline anyone can return the maker's deposit.
+ `examples/verified-secured-loan`: a borrower posts collateral, the first lender to fund the loan receives repayment with interest, or the collateral if the borrower misses the deadline.
+ `examples/verified-crowdfund`: backers pledge toward a goal before a deadline; the creator receives the total if the goal is met, and otherwise every backer can be refunded.
  The pledges are proved to add up to what the contract holds, so no pledge can overflow and every refund is covered.

The swap and the loan trust the ERC-20 tokens they hold to move exactly the amount asked: fee-on-transfer and rebasing tokens break their accounting.
Both have Foundry tests, with tokens that return nothing and tokens that call the sender and the recipient.

### Cross-contract coordination

+ `examples/erc8001-atomic-swap`: a two-party token swap through an ERC-8001 (Agent Coordination Framework) companion contract, with EIP-712 signed intents checked by the companion.
  Reach sequences the proposal, acceptance and execution and restricts the last step to the named counterparty; the signature checks are a trust boundary, and the calls into the companion are listed in `vr_assumptions`.
  Has a Foundry test, and like the ERC-1155 example it compiles with `--companion-check off`.

## Patterns these examples use

### Runtime guards for facts the verifier cannot see

Some facts hold in every run but the verifier cannot use them.
In `examples/verified-erc20`, balances always add up to the total supply, so a recipient's balance can never overflow.
An invariant can state that sum, but it bounds one account at a time, and a transfer changes two.
The examples state such facts as runtime guards:

+ `check` in an API's first function, when the caller can evaluate it before sending the transaction.
  It runs again on chain.
+ `enforce` in the consensus step, when only the chain can evaluate it, such as anything that reads the block time.

The verifier assumes these guards and proves everything else.
Every guard is listed in its example's README, with the reason it is there.
When you add one, make sure it can fail only when something the contract maintains is already wrong, or when the input is genuinely out of range, never on a valid call.

### Sums and counts that are proved

Look for an invariant before you add a guard for a fact about a `Map`.
If each step changes one entry, a sum can be proved with an addition that stops at `UInt.max`, as @{seclink("vsp-map-invariants")} shows.
`Map.sum()` cannot: its own additions must be proved free of overflow.

`examples/verified-bank` and `examples/verified-crowdfund` had guards for this, and now have invariants.
The proof says more than the guards did: a bank that forgets to debit a withdrawal is refused.
`examples/verum/11-village-granary` does the same with a count, which is why it can divide by the number of members.

### Bounds at deployment

Values published at deployment, such as a wager or a term, are bounded there with `check`.
For example, both game examples require `wager <= UInt.max / 2`, because the contract holds two stakes at once.
The registry checks `term <= UInt.max`, which is always true at runtime but lets the verifier prove `UInt.max - term` safe: when it checks a program assuming no participant is honest, the verifier does not otherwise assume that a published `UInt` is at most `UInt.max`.

### Absolute deadlines

`relativeTime(d)` and `relativeSecs(d)` add `d` to the time of the last consensus step, and `reach sol` must prove that this does not overflow.
It cannot by itself, because the verifier does not know when a step runs, only that time does not go back.
The game and DeFi examples therefore compute each step's deadline in the previous consensus step, guard the addition with `enforce`, and pass the result to `absoluteTime`.

## Checking all of them

From the repository root, with the compiler built:

```cmd
$ scripts/check-verified-examples.sh
```

It compiles each example above that has no Foundry test with `verumc --sol`, fails unless `verify.json` reports full verification, and builds the emitted Solidity with the pinned solc.
Pass example names to check only those.
The examples with Foundry tests are deployed by CI as well; to run one locally, run `make` in its directory.

## The other examples

The rest of `examples/` was written for ordinary Reach compiles and serves as the compiler's integration tests.
Many of them make good reading, but expect `reach sol` to reject them until their arithmetic is bounded.
The README of each adapted example above names its original and the changes it needed.
