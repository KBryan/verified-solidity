# verified-rps

Rock, paper, scissors for a wager, compiled to verified Solidity.
Alice deploys and stakes `wager`; Bob matches it.
Each round Alice commits to a hand, Bob plays a hand in the clear, and Alice reveals.
A draw replays the round; the winner takes both stakes.
A player who misses a step's deadline forfeits both stakes to the other.

Adapted from `examples/rps-7-loops`, which does not verify under `reach sol`.

## Compile

```sh
make            # REACH_DOCKER=0 ../../reach sol index.rsh
```

On success `build/` holds `index.main.sol`, `index.main.abi.json` and `index.main.verify.json` (130 theorems, arithmetic included, no assumptions).

## What is proved

+ The contract never pays out more than it holds, and its balance is zero when the game ends: both stakes go to the winner, or to whoever did not time out.
+ While the game is running the contract holds exactly `2 * wager`.
+ Every hand that reaches the outcome computation is rock, paper or scissors, and every finished game has a winner.
+ The full 3×3 outcome table is checked at compile time.
+ No arithmetic overflows or wraps, under any behaviour of either player.
+ Bob cannot learn Alice's hand before playing (`unknowable`), and Alice cannot change the committed hand after committing (`checkCommitment`).

## Guards added for `reach sol`

+ `wager <= UInt.max / 2`, checked when Alice deploys: both stakes are held at once, so `2 * wager` must fit.
+ `deadline <= UInt.max / 2`, checked when Alice deploys: no deadline that large could ever pass, and the bound lets the verifier prove `UInt.max - deadline` cannot wrap.
+ Each step's deadline is computed as an absolute block number, behind a runtime `enforce` that the current block plus `deadline` does not overflow.
  The verifier has no bound on the block number, so this one guard is checked at runtime; it can only fail near 2^256 blocks.
+ The original modular formula for the outcome, `(handAlice + (4 - handBob)) % 3`, overflows for small integer widths, so it is replaced by an explicit table with no arithmetic.
+ Bob's and Alice's hands are rejected unless they are 0, 1 or 2.

## What is not proved

+ **Fairness of play.** Bob sees Alice's commitment but not the hand behind it; the commitment's hiding depends on the salt from `hasRandom`, and `digest` is an uninterpreted function to the verifier.
+ **That the game finishes.** A player who goes silent loses by timeout, but two players who keep drawing can play forever.
+ **Callable from Solidity tooling.** The game keeps Reach's `Participant` structure, so the ABI has only the generated `_reachp_N` functions, driven by Reach's JS runtime.
  Converting it to `API` calls would be a rewrite of the protocol; see `examples/verified-escrow` for an API-style contract.
