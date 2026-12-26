# evm-features-verum

How a Verum program uses parts of Ethereum that the pinned solc 0.8.26, which targets `paris`, does not have.
Each is declared with `Contract.evmRead`, and you can copy the declarations.

| Feature | Kind | Where | From |
|---|---|---|---|
| P-256 signatures, [EIP-7951](https://eips.ethereum.org/EIPS/eip-7951) | precompile | `index.verum` | `osaka` |
| `CLZ`, [EIP-7939](https://eips.ethereum.org/EIPS/eip-7939) | opcode | `index.verum` | `osaka` |
| `BLOBHASH`, [EIP-4844](https://eips.ethereum.org/EIPS/eip-4844) | opcode | `index.verum` | `cancun` |
| Beacon block roots, [EIP-4788](https://eips.ethereum.org/EIPS/eip-4788) | system contract | `beacon-root.verum` | `cancun` |
| Block hashes, [EIP-2935](https://eips.ethereum.org/EIPS/eip-2935) | system contract | `block-hash.verum` | `prague` |

`index.verum` is a vault that pays out for a P-256 signature, the kind that passkeys and secure enclaves make.
It also has a function for each of the two opcodes.
`rejected-trusts-the-answer.verum` does not verify, because it claims something about an answer without checking it.

```sh
REACH_DOCKER=0 ../../reach sol index.verum
./foundry-test/run.sh
```

## What is proved, tested and trusted

- **Proved:** the vault's balance is what it has recorded, and it never pays more than it holds, whatever the precompile answers.
- **Checked when it is deployed:** the constructor verifies a known signature and runs both opcodes. Where one of them is missing, deployment reverts.
- **Tested:** that a valid signature is accepted and an altered one is not, the test vectors of EIP-7951, that a signature works once, and that no amount of gas makes a valid one look invalid.
- **Trusted:** that the code at `0x100` does what EIP-7951 says, and that the bytes for the opcodes do what their comments say. `vr_assumptions` in `build/index.main.verify.json` lists each of them.

The vault holds one key, and nobody can change it. Whoever loses it loses what is in the vault.
This is an example, and nobody has audited it.

## Beacon roots and block hashes: an example for any day

The constructor runs the example, and these two system contracts can forget a block after 8191 slots or blocks, about 27 hours.
So their examples do not name a block, but use the one in which the contract is deployed: `"block.timestamp"` and `"block.number - 1"`.
The same code can be deployed on any day.

The example for block hashes also has an answer, `"blockhash(block.number - 1)"`.
Without it, the contract could be deployed on a chain that has the code of EIP-2935 but does not store hashes in it, where every answer is zero.
`foundry-test/number-only.verum` shows this.
The same code answers zero for blocks from before the chain had EIP-2935, so `block-hash.verum` also refuses a hash of zero in each step.
EIP-4788 keeps the time with each root and refuses a time that it did not store, so it needs no answer.

## The tests

`foundry-test/Reads.t.sol` also attacks the emitted code of a second program, `foundry-test/reads.verum`.
That one reads an address where the tests put code that writes storage, sends ETH, calls back, gives answers of the wrong size, or uses all the gas.
`Code.t.sol` tests two programs that bring EVM code of their own, for `CLZ` (`clz.verum`) and `BLOBHASH` (`blobhash.verum`), and lets strangers call that code directly.
`Beacon.t.sol` puts the real code of EIP-4788 at its address, and makes the call that each block makes to it.
`Deploy.t.sol` does the same for EIP-2935, and with `deploy.verum` it looks at the bytes that such examples send.
`p256-vectors.txt` has the [test vectors of EIP-7951](https://github.com/ethereum/EIPs/blob/master/assets/eip-7951/test-vectors.json), which come from Project Wycheproof, without the repeated ones: the input of each, and `01` if it is valid.
They compile for `paris`, and run on the hardfork that each test chooses, so they need a Foundry that knows `osaka`.
