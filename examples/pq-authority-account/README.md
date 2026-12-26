# pq-authority-account

A port of `PQAuthorityAccount`, an ERC-1271 smart account whose authority is held by post-quantum, stateful hash-based keys ([RFC 8554](https://www.rfc-editor.org/rfc/rfc8554) LMS with SHA-256), from Solidity to Reach.
The original's source, as verified on Etherscan, is in `foundry-test/original/`.

Authority is explicit (each grant commits to a Merkle tree of what it may do), bounded (value per call, value budget, uses, time window), revocable (grant chains, epochs) and single-use (each LMS leaf authorises at most one operation).
The master key, or a grant's key, signs an EIP-712 message for each operation with one leaf of an LMS tree, and the contract verifies the signature on chain.

## What is the same

The port accepts the same keys, key IDs, EIP-712 domain, struct hashes and LMS signatures as the original, so off-chain signing is unchanged, and it accepts and rejects the same operations, with the same effects on its state.
It verifies single-level HSS signatures for every LM-OTS type (W1, W2, W4, W8) and every LMS tree height (H5 to H25), chosen per key at run time, as the original does.

## What differs

- **Two contracts.** The LMS verifier is a contract of its own, `verifier.rsh`, whose view `verifySingleLevel(publicKey, signature, digest)` reverts unless the signature is valid.
  The account calls it, and the deployer gives its address as the account's second constructor argument.
  The original links the verifier in as an internal library; one Reach contract holding both would be too big to deploy.
  The account trusts the verifier's answer, as it trusts the deployer's choice of master key.
- **One entry point.** Every operation goes through `submit(op, auth)`, where `op` is one of `Execute`, `ApproveTyped`, `Grant`, `Revoke`, `Rotate` and `Invalidate`.
  Reach gives every API function its own copy of the code it runs, so six functions would carry six copies of the code they share.
  The result says which operation ran: the call's success and return data, the approval digest, the new grant's ID, or nothing.
- **Typed arguments.** The public key and signature are given as fields (`levels`, `lmsType`, `otsType`, `I`, `T1`; `levels`, `q`, `otsType`, `C`, `y`, `lmsType`, `path`) rather than as `bytes`, and each scope proof as a fixed-size array with a length.
  `Invalidate` takes its nonces as the packed 32-byte words of the original's `uint256[]`, which is what the original hashes.
  `Port.t.sol` shows how to split the original's `bytes` into these fields.
- **Limits.** A scope proof has at most 16 nodes (a scope of up to 65536 items), and one `Invalidate` covers at most 8 nonces.
- **Size.** Both fit the 24 KB limit of EIP-170 on runtime code: the account has about 24.2 KB and the verifier about 14.6 KB.
- **Errors and events.** A failed check reverts with the original's error name as a message, rather than a custom error.
  Events carry the same values under the same names, but none of their fields are indexed.
- **Views.** The account offers `masterKeyId`, `epoch`, `nextGrantId` and ERC-1271 `isValidSignature`.
  The original's pure helpers are views of the verifier: `keyIdOf(publicKey)`, `structHash(op)` for every kind of operation (the original's `grantStructHash` covers only `Grant`), and `domainSeparator(account)` and `hashTypedData(account, structHash)`, which take the account's address.
  The original's views of its maps, `isNonceUsed`, `getGrant`, `getApproval` and `isLive`, would put the account over the size limit, so they are only in the `inspect` build, for tests; their state is in the account's events.

## Compile

```sh
REACH_DOCKER=0 ../../reach sol verifier.rsh
REACH_DOCKER=0 ../../reach sol index.rsh main
REACH_DOCKER=0 ../../reach sol --allow-oversized index.rsh inspect
```

`lms.rsh` holds the LMS code and types that both use, and `encoding.rsh` the operations and their EIP-712 encoding.
`index.rsh` exports two builds of the account: `main`, to deploy, and `inspect`, which adds the views of its maps.
The `inspect` build is over the size limit, so it needs `--allow-oversized`, and only a test network can run it.
Verifying the account records the raw call of `Execute` as an assumption in `build/index.main.verify.json`.

The contract rejects bad requests with `enforce`, not `check`.
A caller cannot know the block time, and a forged signature must fail, so no honest caller can be promised that a request passes.
`enforce` reverts at run time as `check` does, and the proofs that follow it still rely on its condition.

## Test

`foundry-test/run.sh` runs the original and the emitted contracts side by side under Foundry's `forge` (skipped when `forge` is not installed).
It needs OpenZeppelin Contracts 5 for the original: set `OZ5_DIR` to a checkout, or it clones v5.5.0.

```sh
./foundry-test/run.sh
```

LMS signatures come from `foundry-test/lms.py`, an RFC 8554 signer, through `forge`'s ffi cheatcode.
The first test checks that the original accepts its signatures for every parameter set.
The others perform the same operations on both contracts, with the same keys and leaves, and check that both accept or both reject each one, and that they end in the same state (keys, epoch, grants, nonces, approvals, balances).
`PortTest` runs them on the `main` build, comparing what its views show, and checks that it fits EIP-170.
`PortInspectTest` runs them on the `inspect` build, comparing all of the state.
They cover:

- the master's `Execute` for every LM-OTS type and several tree heights, and replays;
- calls that succeed, revert, cannot be paid for, or cannot be given their gas;
- expired operations, unknown grants, wrong keys, signatures for another leaf, corrupted signatures;
- a delegate's `Execute` within and beyond its scope, value limits, proof count and uses, with refunds of failed calls;
- delegation chains up to the depth limit, and revocation by ancestors only;
- `ApproveTyped` and ERC-1271 `isValidSignature`, its replacement rules and expiry, `Invalidate`, and `Rotate` ending grants and approvals.
