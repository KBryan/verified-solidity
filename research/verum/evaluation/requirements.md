# Requirements of the playground contracts

What each program in `examples/verum` should do, written from its description in the [playground README](../../../examples/verum/README.md), its header comment and, for the treasury, [`REQUIREMENT.md`](../evidence/merchant-treasury/generate/REQUIREMENT.md).
They were written before the reference contracts and before the emitted Solidity was read, so that both can be judged against them.

"Refused" means that the call reverts and nothing changes.
Every call that is not said to take money refuses money.
A deadline `d` is a block number: a step is possible in blocks before `d`, and its timeout from block `d` on.

The last column says where the requirement is checked.
"Proved" is a theorem on every compile; the other names are tests in `examples/verum/foundry-test/test`, by contract name.
All 14 are also checked against a hand-written contract, in `Differential.t.sol`.

## 01-hello

| | Requirement | Checked by |
|---|---|---|
| 01-R1 | Anyone can read the greeting `Hello, Verum` until the wave. | `HelloTest` |
| 01-R2 | The first wave, from anyone, returns 42 and ends the program. Later waves are refused. | `HelloTest`, `HelloAuthority` |

## 02-calculator

| | Requirement | Checked by |
|---|---|---|
| 02-R1 | `average(a, b)` is the average rounded down, for any two numbers. | `CalculatorTest`; no overflow is proved |
| 02-R2 | `divide(a, b)` is the quotient rounded down; dividing by 0 is refused. | `CalculatorTest` |
| 02-R3 | Anyone can call both, any number of times. | `CalculatorAuthority` |

## 03-health

| | Requirement | Checked by |
|---|---|---|
| 03-R1 | Health starts at 100 and always stays from 0 to 100. | proved; `HealthTest` |
| 03-R2 | A hit takes `n` away, stopping at 0. A potion adds `n`, stopping at 100. Each returns the new health. | `HealthTest` |
| 03-R3 | Anyone can do both. | `HealthAuthority` |

## 04-inventory

| | Requirement | Checked by |
|---|---|---|
| 04-R1 | Each player holds one item of their own; taking an item replaces it. | `InventoryTest` |
| 04-R2 | Using a sword returns its damage, any number of times. Using nothing returns 0. | `InventoryTest` |
| 04-R3 | A potion with `n` doses can be used `n` times, for 10 points each. | `InventoryTest` |

## 05-coin-toss

| | Requirement | Checked by |
|---|---|---|
| 05-R1 | Alice deploys with a commitment, a stake that she pays, and two deadlines. A stake above `UInt.max / 2` is refused. | `CoinTossTest` |
| 05-R2 | Before `guessBy`, the first account to guess and pay the same stake is Bob. | `CoinTossTest`, `CoinTossAuthority` |
| 05-R3 | Bob cannot know the toss when he guesses. | proved |
| 05-R4 | Before `revealBy`, only Alice can open the commitment, and only with the committed value. The winner receives both stakes. | `CoinTossTest`, `CoinTossAuthority` |
| 05-R5 | If nobody guesses in time, Alice recovers her stake. If Alice does not open it in time, Bob receives both. | `CoinTossLiveness` |
| 05-R6 | Neither player can lock up the other's stake. | finding F6 |
| 05-R7 | Nothing is left when the program ends. | proved; `CoinTossBalance` |
| 05-R8 | However late Bob plays, Alice has time to reveal. Deadlines in another order are refused. | `CoinTossTest`, `CoinTossLiveness` |

## 06-rock-paper-scissors

| | Requirement | Checked by |
|---|---|---|
| 06-R1 | As level 05, with a hand of 0, 1 or 2 in place of the toss. Any other hand is refused, from either player. | `RpsTest` |
| 06-R2 | The winner receives both stakes; a draw returns each. | `RpsTest` |
| 06-R3 | Bob cannot know Alice's hand when he plays. | proved |
| 06-R4 | If nobody plays in time, Alice recovers her stake. If Alice does not open her hand in time, Bob receives both. | `RpsLiveness` |
| 06-R5 | Neither player can lock up the other's stake. | finding F6 |
| 06-R6 | Nothing is left when the program ends. | proved; `RpsBalance` |
| 06-R7 | However late Bob plays, Alice has time to reveal. Deadlines in another order are refused. | `RpsTest`, `RpsLiveness` |

## 07-merchant-shop

| | Requirement | Checked by |
|---|---|---|
| 07-R1 | The merchant deploys with a price above 0 and a stock worth at most `UInt.max`. | `ShopTest` |
| 07-R2 | Anyone can buy up to what is left, for exactly quantity times price, and learns what is left. | `ShopTest`, `ShopAuthority` |
| 07-R3 | The merchant is paid at once; the contract never holds money. | proved; `ShopBalance` |
| 07-R4 | Each sale emits `sold` with the buyer and the quantity. | `ShopDifferential` |
| 07-R5 | The price and the remaining stock can be read while anything is left. When nothing is, the program ends. | `ShopTest`, `ShopDifferential` |

## 08-escrow

| | Requirement | Checked by |
|---|---|---|
| 08-R1 | The buyer deploys with a seller, an amount that they pay, and a deadline. | `EscrowTest` |
| 08-R2 | Before the deadline only the buyer decides: approve pays the seller, decline refunds the buyer. | `EscrowTest`, `EscrowAuthority` |
| 08-R3 | From the deadline on, the deposit goes back to the buyer. | `EscrowTest`, `EscrowLiveness` |
| 08-R4 | Nothing is left when the program ends. | proved; `EscrowBalance` |

## 09-auction

| | Requirement | Checked by |
|---|---|---|
| 09-R1 | The seller deploys with a reserve and a deadline. | `AuctionTest` |
| 09-R2 | Before the deadline anyone can bid, paying exactly the bid. It must be higher than the reserve and the highest bid. | `AuctionTest`, `AuctionAuthority` |
| 09-R3 | The previous bid is returned at once. | `AuctionTest` |
| 09-R4 | The contract holds exactly the highest bid. | proved; `AuctionBalance` |
| 09-R5 | From the deadline on, the auction closes and the seller receives the highest bid. | `AuctionTest`; who can close it: finding F5 |
| 09-R6 | No bidder can stop others from bidding. | finding F4 |

## 10-multisig-treasury

| | Requirement | Checked by |
|---|---|---|
| 10-R1 | The deployer names three different owners. Repeated owners are refused. | `MultisigTest` |
| 10-R2 | Anyone can deposit. | `MultisigAuthority` |
| 10-R3 | Only an owner can propose a payment. A new proposal replaces the last. | `MultisigAuthority`, `MultisigTest` |
| 10-R4 | Only an owner other than the proposer can approve. The payment is then made, once. | proved for each payment; `MultisigTest` |
| 10-R5 | A payment larger than the treasury is refused. | `MultisigTest` |
| 10-R6 | Approving when nothing is proposed changes nothing. | `MultisigDifferential` |
| 10-R7 | An approval gives the number, payee and amount of the proposal, and is refused if any of them differs from the current one. | proved for each payment; `MultisigAuthority`, `MultisigLiveness` |

## 11-village-granary

| | Requirement | Checked by |
|---|---|---|
| 11-R1 | Anyone can join, once. | `GranaryTest` |
| 11-R2 | Anyone can donate. | `GranaryAuthority` |
| 11-R3 | Each member can take one ration. | `GranaryTest`, `GranaryAuthority` |
| 11-R4 | Each member takes an equal share of what is there, with the members who have not taken theirs. | `GranaryTest`, `GranaryLiveness`; finding F1 |
| 11-R5 | The granary holds exactly what is recorded. | proved; `GranaryBalance` |

## 12-agent-coordination

| | Requirement | Checked by |
|---|---|---|
| 12-R1 | The proposer deploys with two different workers, a share for each that they pay for, and a deadline. | `CoordinationTest` |
| 12-R2 | Before the deadline each worker can accept for themselves only. Accepting twice counts once. | `CoordinationTest`, `CoordinationAuthority` |
| 12-R3 | Once both accepted, and before the deadline, anyone can execute, which pays both. | that both accepted is proved; `CoordinationAuthority` |
| 12-R4 | Until both accepted, only the proposer can cancel, which refunds them. | `CoordinationTest`, `CoordinationAuthority` |
| 12-R5 | From the deadline on, the proposer recovers the reward. | `CoordinationTest`, `CoordinationLiveness` |
| 12-R6 | Nothing is left when the program ends. | proved; `CoordinationBalance` |

## 13-token-vault

Written on 2026-12-25 from the [spec](../../../specs/verum-erc20-vault.md), by the author of the program and of the reference contract.

| | Requirement | Checked by |
|---|---|---|
| 13-R1 | Anyone can deposit any amount above 0 that they own, unless the total would reach `UInt.max`. | `VaultTest`, `VaultAuthority` |
| 13-R2 | The deposit is credited to whoever made it. | `VaultTest`; the verifier does not notice another account |
| 13-R3 | Each account can withdraw up to what it has, and receives it. | `VaultTest`, `VaultAuthority`; that it is debited is proved, that it is paid is not |
| 13-R4 | Nobody else's balance changes. | `VaultTest`, `VaultDifferential` |
| 13-R5 | The accounts add up to what the vault holds. | proved; `VaultDifferential` |
| 13-R6 | Everyone can withdraw everything, whatever the others do, if the token pays them. | `VaultLiveness` |
| 13-R7 | The deployer has no power over the accounts. | `VaultAuthority` |

## 14-pull-auction

Written on 2026-12-26 by the author of the program and of the reference contract.

| | Requirement | Checked by |
|---|---|---|
| 14-R1 | The seller deploys with a reserve and a deadline. | `PullAuctionTest` |
| 14-R2 | Before the deadline anyone can bid, paying exactly the bid. It must be higher than the reserve and the highest bid. | `PullAuctionTest`, `PullAuctionAuthority` |
| 14-R3 | The previous bid is owed to whoever made it, who can collect it at any time, once. | `PullAuctionTest`, `PullAuctionLiveness`; that it is recorded and crossed out is proved, to whom is not |
| 14-R4 | From the deadline on, anyone can close the auction, once. The highest bid is then owed to the seller. | `PullAuctionTest`, `PullAuctionAuthority` |
| 14-R5 | The contract holds exactly the highest bid and what it owes. | proved; `PullAuctionBalance` |
| 14-R6 | Nobody can stop others from bidding, closing or collecting. | `PullAuctionTest`, `PullAuctionLiveness` |

## merchant-treasury

| | Requirement | Checked by |
|---|---|---|
| T-R1 | Anyone can pay in, and learns the new balance. | `TreasuryTest`, `TreasuryAuthority` |
| T-R2 | Only the merchant can spend, and receives the money. | proved; `TreasuryAuthority` |
| T-R3 | Spending succeeds exactly when the treasury holds enough. | never too much is proved; `TreasuryTest` |
| T-R4 | It keeps working for any number of payments and spends. | `TreasuryDifferential`, 64 actions |

