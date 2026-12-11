# verified-erc721

An ERC-721 non-fungible token (with ERC-165, the Metadata extension and a
fixed `totalSupply` view) that verifies under `reach sol`.
It is a hardened copy of the `main` app in [`../ERC721`](../ERC721): the
original fails `reach sol`, because `reach sol` always proves arithmetic
safety and the original's balance counters could, as far as the verifier can
tell, underflow or overflow.

## Compile

```sh
REACH_DOCKER=0 ../../reach sol index.rsh
# or: make
```

`build/` then holds `index.main.sol`, `index.main.abi.json` and
`index.main.verify.json` (594 theorems, `vr_verified: true`).
The emitted contract compiles with solc 0.8.26 and `evmVersion: paris`.
Turn the optimizer on when you compile it yourself: without it the runtime
code is about 37.5 KB, over the 24 KB EIP-170 limit; with it (200 runs) it
is about 20.8 KB.

## What is proved

- The contract never holds funds (`balance() == 0` is a loop invariant).
- No balance counter underflows or overflows.
- Every `check` holds whenever an honest frontend calls the API.

## Runtime guards added

Each owned token is counted in its owner's entry of `balances`, so in a
correct run the counters can never underflow or exceed the number of tokens.
That fact relates two `Map`s (`owners` and `balances`), which a loop
invariant cannot express, so the verifier cannot use it.
These `check`s state it as a precondition instead; they can only fail if the
contract's bookkeeping were already wrong.

| API | Guard | Why |
|---|---|---|
| `transferFrom`, `safeTransferFrom` | `balanceOf(from) > 0` | `balances[from] - 1` |
| `transferFrom`, `safeTransferFrom` | `balanceOf(to) < UInt.max` | `balances[to] + 1` |
| `mint` | `balanceOf(to) < UInt.max` | `balances[to] + 1` |
| `burn` | `balanceOf(owner) > 0` | `balances[owner] - 1` |

## Other change from `../ERC721`

`burn` now deletes the token's owner and approval entries.
The original set the owner to the zero address, so a burned token still
"existed": `ownerOf` returned the zero address instead of reverting, and
the token id could never be minted again.

## What is not proved

- **The receiver callback.** `safeTransferFrom` calls `onERC721Received` on
  the recipient when it is a contract. The verifier treats its return value
  as arbitrary; the contract checks it at runtime. `verify.json` lists this
  call, and the `Contract.fromAddress` lookup before it, in `vr_assumptions`.
  The callback runs after the transfer is recorded, as in OpenZeppelin.
- **`totalSupply`.** It is the number the deployer supplied, not a count of
  minted tokens; the Enumerable extension is not implemented.
- **Who may mint.** Only the deployer, by design; there is no supply cap.
