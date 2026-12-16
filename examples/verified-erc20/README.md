# verified-erc20

A fixed-supply ERC-20 token (with ERC-165) that verifies under `reach sol`.
It is the `main` app of [`../ERC20`](../ERC20) with arithmetic verification on.
The original fails `reach sol`, because `reach sol` always proves arithmetic safety and the verifier cannot see that crediting a recipient never overflows.

## Compile

```sh
REACH_DOCKER=0 ../../reach sol index.rsh
# or: make
```

`build/` then holds `index.main.sol`, `index.main.abi.json` and `index.main.verify.json` (82 theorems, `vr_verified: true`, empty `vr_assumptions`).
The ABI carries the standard names: `transfer`, `transferFrom`, `approve`, `balanceOf`, `allowance`, `totalSupply`, `name`, `symbol`, `decimals` and `supportsInterface`, with the `Transfer` and `Approval` events.

## What is proved

- The contract never holds network tokens (`balance() == 0` is a loop invariant).
- A transfer never moves more than the sender's balance, and `transferFrom` never more than the allowance.
- No balance or allowance underflows or overflows.

## Runtime guard added

| Where | Guard | Why |
|---|---|---|
| internal `transfer_` | `enforce(balanceOf(to) <= UInt.max - amount)` | `balances[to] + amount` |

All balances sum to `totalSupply`, which is a `UInt`, so no balance can overflow and the guard never fails.
That sum is over every entry of a `Map`, which the verifier cannot express, so the guard states the fact at runtime instead.

## What is not proved

- **The sum of balances equals `totalSupply`.** It holds by construction (the deployer receives the whole supply and transfers only move it), but it is not a theorem the verifier checks.
- **`approve` front-running.** As in the EIP, changing a non-zero allowance to another non-zero value lets the spender use both. Set it to zero first.
- **The zero address.** The deployer supplies it at deployment; transfers to it are rejected.
