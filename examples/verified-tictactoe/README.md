# verified-tictactoe

Tic-tac-toe for a wager, compiled to verified Solidity.
Both players stake `wagerAmount`; a commit-reveal coin flip decides who moves first, and the players then alternate moves on chain.
The winner takes both stakes; a full board with no line returns each stake.
A player who misses a step's deadline forfeits both stakes to the other.

Adapted from `examples/ttt`, which does not verify under `reach sol` and has no timeouts.

## Compile

```sh
make            # REACH_DOCKER=0 ../../reach sol index.rsh
```

On success `build/` holds `index.main.sol`, `index.main.abi.json` and `index.main.verify.json` (262 theorems, arithmetic included, no assumptions).

## What is proved

+ The contract never pays out more than it holds, and its balance is zero when the game ends.
+ While the game is running the contract holds exactly `2 * wagerAmount`.
+ Every move is on the board and into an empty cell (`applyMove` requires both), whatever the players send.
+ No arithmetic overflows or wraps, under any behaviour of either player.

## Guards added for `reach sol`

+ `wagerAmount <= UInt.max / 2`, checked when A deploys: both stakes are held at once.
+ `deadline <= UInt.max / 2`, checked when A deploys, so the verifier can prove `UInt.max - deadline` cannot wrap.
+ Each step's deadline is an absolute block number, behind a runtime `enforce` that the current block plus `deadline` does not overflow; the verifier has no bound on the block number.
+ The coin flip compares parities, `(coinFlipA % 2) == (coinFlipB % 2)`, instead of adding them.
+ The payout transfers `2 * wagerAmount` or `wagerAmount` directly instead of multiplying by a payout factor.
+ Timeouts are new: the original could lock both stakes if a player stopped moving.

## What is not proved

+ **Fairness of the coin flip.** A commits to a random value before B picks theirs; A can refuse to reveal, but then forfeits the whole pot. `digest` is an uninterpreted function to the verifier.
+ **That the game finishes.** It does, because the board fills within nine moves and each move has a deadline, but the verifier does not prove termination.
+ **Callable from Solidity tooling.** The game keeps Reach's `Participant` structure, so the ABI has only the generated `_reachp_N` functions, driven by Reach's JS runtime.
  Converting it to `API` calls would be a rewrite of the protocol.
