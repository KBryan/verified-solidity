# {#guide-verified-solidity-examples} Verified Solidity examples

The repository has about 250 examples, written for Reach's ordinary compile.
Most of them do not compile under `reach sol`, because `reach sol` always proves arithmetic safety and they were not written with that in mind.
The examples on this page do: each one verifies under `reach sol`, and CI checks it on every change.
Each directory has an `index.rsh`, a `README.md` that says what is proved, which runtime guards were added and why, and what is not proved, and a `Makefile` whose default target runs `reach sol`.

If you are new to `reach sol`, start with [Getting started with verified Solidity](##guide-verified-solidity-start).
To write your own contract, read [the programming guide](##guide-verified-solidity-programming).

## The examples

### Getting started

+ `examples/verified-escrow`: the one-shot escrow from the getting-started guide.
  A buyer deposits a price, then releases it to the seller or takes a refund.
+ `examples/verified-escrow-deadline`: the same escrow with a deadline, after which anyone can return the deposit, and a Foundry test of who is paid.
+ `examples/verified-bank`: a pool of ether with one balance per account, and a Foundry test of the accounts.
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
  A `Map.all` loop invariant bounds each pledge by the total raised, which is what proves a backer's running pledge cannot overflow.

The swap and the loan trust the ERC-20 tokens they hold to move exactly the amount asked: fee-on-transfer and rebasing tokens break their accounting.
Both have Foundry tests, with tokens that return nothing and tokens that call the sender and the recipient.

### Cross-contract coordination

+ `examples/erc8001-atomic-swap`: a two-party token swap through an ERC-8001 (Agent Coordination Framework) companion contract, with EIP-712 signed intents checked by the companion.
  Reach sequences the proposal, acceptance and execution and restricts the last step to the named counterparty; the signature checks are a trust boundary, and the calls into the companion are listed in `vr_assumptions`.
  Has a Foundry test, and like the ERC-1155 example it compiles with `--companion-check off`.

## Patterns these examples use

### Runtime guards for facts the verifier cannot see

Some facts hold in every run but cannot be stated to the verifier.
The commonest here is a sum over a `Map`: ERC-20 balances always add up to the total supply, so a recipient's balance can never overflow, but these examples do not prove it.
The examples state such facts as runtime guards:

+ `check` in an API's first function, when the caller can evaluate it before sending the transaction.
  It runs again on chain.
+ `enforce` in the consensus step, when only the chain can evaluate it, such as anything that reads the block time.

The verifier assumes these guards and proves everything else.
Every guard is listed in its example's README, with the reason it is there.
When you add one, make sure it can fail only when something the contract maintains is already wrong, or when the input is genuinely out of range, never on a valid call.

`Map.sum()` and `Map.size()` do not help under `reach sol`: their own additions must be proved free of overflow, and they cannot be.
A sum can be proved with an addition that stops at `UInt.max`, as @{seclink("vsp-map-invariants")} shows; these examples were written before that was known.

### Bounds at deployment

Values published at deployment, such as a wager or a term, are bounded there with `check`.
For example, both game examples require `wager <= UInt.max / 2`, because the contract holds two stakes at once.
The registry checks `term <= UInt.max`, which is always true at runtime but lets the verifier prove `UInt.max - term` safe: when it checks a program assuming no participant is honest, the verifier does not otherwise assume that a published `UInt` is at most `UInt.max`.

### Absolute deadlines

`relativeTime` and `relativeSecs` do not verify under `reach sol` on their own: they add the delay to the time of the last consensus step, which the verifier cannot bound, so the addition cannot be proved free of overflow unless the program has already guarded the same sum.
The game and DeFi examples instead compute each step's deadline in the previous consensus step, guard the addition with `enforce`, and pass the result to `absoluteTime`.

## Checking all of them

From the repository root, with the compiler built:

```cmd
$ scripts/check-verified-examples.sh
```

It compiles each example above that has no Foundry test with `reachc --sol`, fails unless `verify.json` reports full verification, and builds the emitted Solidity with the pinned solc.
Pass example names to check only those.
The examples with Foundry tests are deployed by CI as well; to run one locally, run `make` in its directory.

## The other examples

The rest of `examples/` was written for ordinary Reach compiles and serves as the compiler's integration tests.
Many of them make good reading, but expect `reach sol` to reject them until their arithmetic is bounded.
The README of each adapted example above names its original and the changes it needed.
