# erc1271-verum

A wallet that other contracts ask whether a message is signed, as [ERC-1271](https://eips.ethereum.org/EIPS/eip-1271) says.

1. The Owner deploys it.
2. The Owner calls `approve` with the hash of a message, and `revoke` to take that back.
3. Any contract calls `isValidSignature(hash, signature)`, which answers `0x1626ba7e` if the hash is approved, and `0xffffffff` if not.
4. The Owner can call `close`, and then no hash is valid.

## Compile and test

```sh
REACH_DOCKER=0 ../../reach sol index.verum
./foundry-test/run.sh
```

`rejected-two-answers.verum` gives two functions the same name and arguments.
The compiler refuses it, because nobody could say which one answers.

## What to copy

- **`isValidSignature as "isValidSignature"`.** Without `as`, the function is only `Wallet_isValidSignature`, and a caller that follows the standard does not find it.
- **A view that reads a `Map`**, set once before the `reduce`, so that it always shows the current approvals.

## What is not proved

- **That this is what ERC-1271 says.** The compiler fixes the name, and knows nothing about the standard.
  The Foundry test checks the selector, the types and the answers.
- **Anything about the signature.** It is ignored: the Owner's own transaction is the approval.
  A wallet that checks a signature needs more than this.
- **That a caller asks about the right hash.** An approval holds for everybody who asks, until it is revoked.
