# sha256-rawcall

Exercises the primitives for contracts that check outside cryptography or make calls chosen at run time:

- `sha256(bytes)` hashes exactly the bytes of a `Bytes(n)` or `BytesDyn`, giving `Bytes(32)`.
- `keccak256(bytes)` does the same with Ethereum's Keccak-256, as Solidity's `keccak256` does.
- Both accept several values and hash their concatenated bytes, as `abi.encodePacked` does in Solidity.
- `Bytes.fromUInt(x, n)` encodes a `UInt` as `n` big-endian bytes, as hash-based signatures such as LMS need; the verifier must prove that `x` fits.
- `Bytes.toUInt(b)` reads a `Bytes(n)` as a big-endian `UInt256`, and `Bytes.fromAddress(a)` gives an address as `abi.encode` does.
- `BytesDyn.length(d)` and `BytesDyn.slice(d, start, n)` read calldata-like byte strings, such as a call's selector.
- `Array.range(n)` gives an array whose `map` and `reduce` compile to a loop, however large `n` is, unless their body has effects other than map writes and events.
- `thisViewSecs()` is the time at which a view is read.
- `Contract.rawCall(target).pay(amount)(calldata, gas)` calls `target` with `calldata` as given and exactly `gas` gas, and returns `[ok, returnData]` instead of reverting when the call fails.

The program is a small API contract: most entry points hash or encode their arguments, and `call` and `send` make a raw call with the caller's payment, then return whatever is left (everything, if the call failed) to the caller.
The deployer names a token, which the contract therefore tracks.

## Compile

```sh
REACH_DOCKER=0 ../../reach sol index.rsh
```

Verification records the raw call as an assumption in `build/index.main.verify.json`: the verification engine knows nothing about its result, or about how much of the payment came back, which is why `call` transfers `balance()` away afterwards.

## Test

`foundry-test/run.sh` runs the emitted contract under Foundry's `forge` (skipped when `forge` is not installed):

```sh
./foundry-test/run.sh
```

It runs the tests at the gas prices of Paris, Osaka and Amsterdam, on which a raw call's gas check depends.

It checks SHA-256 and Keccak-256 test vectors (including a `Bytes(64)`, which Solidity stores as two chunks, an array and several arguments), an EIP-712 digest, `Bytes.fromUInt` against Solidity's packed integers (including an LMS leaf hash, and a value that does not fit), `Bytes.toUInt`, `Bytes.fromAddress`, `BytesDyn.length` and `BytesDyn.slice` (including out-of-bounds slices), a loop over `Array.range`, `thisViewSecs`, and that a raw call:

- returns the callee's data and forwards the payment on success;
- returns the revert data and refunds the payment on failure, without reverting;
- gives the callee all of the requested gas, at every outer gas limit, with a cold target and a payment attached, also if the target is an account that delegates to other code (EIP-7702);
- reverts when the requested gas cannot be forwarded;
- treats a callee that runs out of its own gas as a failure;
- cannot re-enter the contract;
- cannot target a token the contract tracks, so it cannot approve someone to take the contract's tokens later;
- can send value to an account with no code.
