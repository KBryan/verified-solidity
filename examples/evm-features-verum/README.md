# evm-features-verum

A vault that pays out for a P-256 signature, the kind that passkeys and secure enclaves make.
It checks the signature with the precompile of [EIP-7951](https://eips.ethereum.org/EIPS/eip-7951), through `Contract.evmRead`.
The pinned solc 0.8.26 targets `paris`, which is years older than the precompile.

```sh
REACH_DOCKER=0 ../../reach sol index.verum
./foundry-test/run.sh
```

## What is proved, tested and trusted

- **Proved:** the vault's balance is what it has recorded, and it never pays more than it holds, whatever the precompile answers.
- **Checked when it is deployed:** the constructor verifies a known signature. Where the precompile is missing, deployment reverts.
- **Tested:** that a valid signature is accepted and an altered one is not, that a signature works once, and that no amount of gas makes a valid one look invalid.
- **Trusted:** that the code at `0x100` does what EIP-7951 says. `vr_assumptions` in `build/index.main.verify.json` lists it.

The vault holds one key, and nobody can change it. Whoever loses it loses what is in the vault.
This is an example, and nobody has audited it.

## The tests

`foundry-test/Reads.t.sol` also attacks the emitted code of a second program, `foundry-test/reads.verum`.
That one reads an address where the tests put code that writes storage, sends ETH, calls back, gives answers of the wrong size, or uses all the gas.
`Code.t.sol` tests two programs that bring EVM code of their own, for `CLZ` (`clz.verum`) and `BLOBHASH` (`blobhash.verum`), and lets strangers call that code directly.
They compile for `paris`, and run on the hardfork that each test chooses, so they need a Foundry that knows `osaka`.
