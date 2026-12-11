# verified-escrow

The one-shot escrow from the [getting-started guide](../../docs/src/guide/verified-solidity-start/index.md).
The Seller deploys with a price, a Buyer deposits exactly that price, and the Buyer then either releases the funds to the Seller or takes a refund.

## Compile

```sh
REACH_DOCKER=0 ../../reach sol index.rsh
# or: make
```

`build/` then holds `index.main.sol`, `index.main.abi.json` and `index.main.verify.json` (15 theorems, `vr_verified: true`, empty `vr_assumptions`).

## ABI

| Function | Purpose |
|---|---|
| `constructor((uint256,uint256))` | Deploy with `(0, price)`. The deployer becomes the Seller. |
| `Buyer_deposit() payable returns (bool)` | Send exactly `price` wei. The caller becomes the buyer. |
| `Buyer_settle(bool) payable returns (bool)` | `true` pays the Seller, `false` refunds the buyer. Only the buyer may call it. |

## What is proved

- The deposit is paid out exactly once, to the Seller or back to the buyer, and the contract ends with a zero balance.
- Every transfer is covered by the balance.
- No arithmetic overflows.

## What is not proved

- **Liveness.** If the buyer deposits and never settles, the Seller is never paid and the deposit stays locked.
  A production escrow adds a deadline after which either side can force settlement; see the [timeout guide](../../docs/src/guide/timeout/index.md).
