# escrow-verum-algo

[`escrow-verum`](../escrow-verum/index.verum) compiled for Algorand.
Only `connectors: [ALGO]` differs.

`reach sol` emits only Solidity, so compile this with `reachc index.verum`.
It needs `goal` on `PATH`; `scripts/goal-devnet` can stand in for it, see `AGENTS.md`.

## Test

The Haskell suite compiles and verifies the program and compares the output with `index.txt`.
`devnet-test/run.sh` also deploys it to a private Algorand devnet and calls it.
That test is not part of CI.

```sh
./devnet-test/run.sh
```

It needs Docker, `z3`, `solc` and a built `reachc`.
It uses `$REACHC`, then `reachc` on `PATH`, then the newest build under `hs/.stack-work`.
The first run downloads about 2 GB of images.
The network has no internet access or published ports, and is removed at the end.

| Scenario | Expected |
|---|---|
| The Buyer releases | The Seller gets the price |
| The Buyer takes a refund | The Buyer gets the price back |
| A stranger settles | Refused by the contract |
| A deposit of 1 microALGO too little or too much | Refused by the contract |
| A deposit that also closes the payer's account to the escrow | Refused by the contract |
| Settling before the deposit, or depositing twice | Refused by the client |
| A payment sent with `settle`, which takes none | Refused by the contract |
| A deposit that closes out, or a payment with `settle`, in a non-network token | Refused by the contract |

The token scenario uses `devnet-test/token.rsh`, a similar escrow that also has a `Map`.
"Refused by the contract" is checked with a client that was changed to send the bad transaction.
Out-of-order calls are not tested that way.

The contract cannot refuse every unexpected payment; see `docs/src/networks/index.md`.

## What it does not show

- Reach's proofs are about the program, not the generated TEAL. These scenarios are evidence, not a proof.
- The devnet and the JavaScript runtime are the published Reach 0.1.13 images, not this repository's `js/stdlib`.
  A current Algorand node may behave differently, so try TestNet before MainNet.
