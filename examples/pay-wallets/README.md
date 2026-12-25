# pay-wallets

Shows that a contract can pay ether to a smart-contract wallet, however much gas the wallet needs, and that nobody can use the contract while it pays.

| Program | What it does |
|---|---|
| `main` | pays at most three claims from 20 wei, one or two payments at a time |
| `mixed` | pays ether, a token, and ether again, around a remote call that may send ether back, in one step |
| `untracked` | pays out whatever it is sent, with `getUntrackedFunds()` |
| `early` | pays while it is being deployed |

Compiled with Reach from before 2026/12/24, these give a recipient 2,300 gas, so a wallet that writes to storage when it is paid reverts the step.
With more gas and no lock, `main` would pay nine claims, although three is the most that it is proved to pay.

While a recipient is paid, every step and every view of the contract is refused, and so is ether sent back to it.
A recipient that refuses the ether reverts the step, and every other payment in it.
So does one that uses all the gas it is given, at the expense of whoever runs the step.

## Compile

```sh
REACH_DOCKER=0 ../../reach sol index.rsh
```

## Test

`foundry-test/run.sh` runs the emitted contracts under Foundry's `forge` (skipped when `forge` is not installed):

```sh
./foundry-test/run.sh
```

The recipient writes to storage, refuses, returns a lot of data, uses all its gas, sends the money back, or calls the contract again.
After each attack, the tests use the contract to its end, and count what it paid.
`verified-bank`, `verified-escrow-deadline` and `verified-secured-loan` use the same wallet in their tests.
