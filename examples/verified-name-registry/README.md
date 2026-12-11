# verified-name-registry

An ENS-style name registry that verifies under `reach sol`.
Names are 32-byte nodes, for example an ENS namehash computed off-chain.

- `Registrar_register(node, addr)`: pay `fee` to own a free or expired name for `term` seconds, pointed at `addr`. Returns the expiry time.
- `Registrar_renew(node)`: anyone may pay `fee` to extend a live name by `term`. Returns the new expiry.
- `Owner_setAddr(node, addr)` and `Owner_transfer(node, newOwner)`: the owner of a live name may repoint or transfer it.
- `owner(bytes32)`, `addr(bytes32)`, `expires(bytes32)`, `fee()`, `term()`: read functions. `owner` and `addr` have the same signatures as ENS's registry and resolver, and return the zero address for a name never registered.

Every fee goes to the treasury in the same transaction, so the contract never holds funds.
There is no admin: once deployed, nobody can change the fee, take names away or stop the registry.

## Compile

```sh
REACH_DOCKER=0 ../../reach sol index.rsh
# or: make
```

`build/` then holds `index.main.sol`, `index.main.abi.json` and `index.main.verify.json` (118 theorems, `vr_verified: true`, empty `vr_assumptions`).

## What is proved

- The contract's balance is zero after every call: each fee is forwarded in full.
- Every transfer is covered by the balance.
- No arithmetic overflows: computing an expiry cannot wrap around.
- Only the recorded owner can repoint or transfer a name.

## Runtime guards

Checks that read the block time use `enforce`: the time is known only once the transaction is in a block, so a frontend cannot check it in advance and the verifier cannot prove it.
The verifier assumes these and proves everything else.

| API | Guard |
|---|---|
| `register` | the name is free or expired |
| `register`, `renew` | the new expiry fits in a `UInt` |
| `renew` | the name has not expired |
| `setAddr`, `transfer` | the name has not expired |

The deployment also checks `term <= UInt.max`.
It is always true, but it is needed: without it the verifier does not use the fact that the published `term` is a `UInt`, and cannot prove `UInt.max - term` safe.

## What is not proved, and differences from ENS

- **Views do not read the clock.** `owner` and `addr` still return an expired name's last owner and address.
  Callers must compare `expires(node)` with the current block time.
- **No hierarchy.** There are no subnodes, no resolver contracts, no TTLs and no grace period: a name is free to register again the moment it expires.
- **Namehash is computed off-chain.** Reach has no raw-bytes `keccak256`, so the contract cannot derive a node from a label.
- **The zero address and treasury** are deployment parameters that the deployer chooses.
