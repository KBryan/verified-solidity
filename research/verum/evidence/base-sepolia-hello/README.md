# Evidence: a verified Verum contract on Base Sepolia

Recorded on 2026-12-22 at commit `b137f36`, with `reachc` built from this repository, Z3 4.12.5, solc 0.8.26 and forge 1.10.1 on macOS (arm64).

## What was done

[`01-hello`](../../../../examples/verum/01-hello/index.verum) was verified, deployed to Base Sepolia (chain 84532) and called, with `scripts/verum-testnet.sh`.
The deployment was confirmed at 2026-12-23 01:10:30 UTC.

| Step | Transaction | Result |
|---|---|---|
| `fund --broadcast` | [`0x61cd5742…`](https://sepolia.etherscan.io/tx/0x61cd57425f6b4823314ccfbda4470ff92edb2681e09cb1d3635fc1c253b194bc) on Ethereum Sepolia | 0.01 ETH arrived on Base Sepolia |
| `deploy --broadcast` | [`0x15f1d4df…`](https://sepolia.basescan.org/tx/0x15f1d4dff2087942c14cf192fb2300e3bb07a4b5a0fc4c1284a2bda170cc68af), block 75331809, 527,660 gas | 5 theorems proved; the code on chain equals the code that was built |
| Read `Hello_greeting()` | none (a call) | `Hello, Verum` |
| `wave --broadcast` | [`0xbbb10b51…`](https://sepolia.basescan.org/tx/0xbbb10b51eaa8e941033f865e872c08147080d0e1a478fffe701b90de900c346e), block 75331887, 35,812 gas | the receipt's log holds the answer, 42 |
| `wave --broadcast` again | none sent; the deployer's nonce did not change | refused with `ReachError(7)` |

- Contract: [`0x7a7b712f71f98875c5b8e77a8a85161d48ca7b97`](https://sepolia.basescan.org/address/0x7a7b712f71f98875c5b8e77a8a85161d48ca7b97)
- Source: [verified on Basescan](https://sepolia.basescan.org/address/0x7a7b712f71f98875c5b8e77a8a85161d48ca7b97#code) after the deployment, with `forge verify-contract` and the build settings of `scripts/verum-testnet.sh`
- Deployer: `0xF29b60d327205BEE5dFDCC8c221f6af3f426d6B1`
- SHA-256 of the emitted `index.main.sol`, compiled again after the deployment with the command below: `a4bb26e711f41fe00619a7dfff6982a63e055802e65e3832154880c74827bc3c`

## Checking it

The program ends after one wave, so calling the contract now reverts: `Guest_wave()` with `ReachError(11)` and `Hello_greeting()` with `ReachError(7)`.
The transactions and the code remain:

```bash
scripts/reach-sol -o out examples/verum/01-hello/index.verum && shasum -a 256 out/index.main.sol
cast receipt 0xbbb10b51eaa8e941033f865e872c08147080d0e1a478fffe701b90de900c346e --rpc-url https://sepolia.base.org   # the last log's data is 0x2a, 42
cast code 0x7a7b712f71f98875c5b8e77a8a85161d48ca7b97 --rpc-url https://sepolia.base.org
```

## What this does not show

- It is one small contract that holds no money, on a test network, run once.
- The proofs are about the program. That the chain runs the same code rests on the comparison with the build, and on solc.
