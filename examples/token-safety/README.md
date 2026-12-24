# token-safety

Shows that nothing a contract calls can start another step before the running one is done.
A token that calls its sender or recipient, as ERC-777 does, a remote contract, and the constructor of a new contract are all refused.

| Program | What it does |
|---|---|
| `main` | pays at most three claims from 20 tokens |
| `mixed` | pays a token, calls another contract, and pays another token, in one step |
| `children` | makes at most three contracts, and pays for each |
| `early` | pays a token while it is being deployed |
| `own` | pays, burns and destroys a token of its own |

Compiled with Reach from before 2026/12/24, `main` pays nine claims, although three is the most that it is proved to pay.

Views are refused while a token transfer or a constructor runs, because they would show the state from before the step.
They can be read during a remote call.

Tokens that return nothing, such as USDT, are accepted.
A token that returns `false`, and an address without code, revert the step.
Tokens that take a fee on transfer or that rebase are not supported, and nothing detects them.

## Compile

`Child.sol` is a companion contract with nothing for `solc` to prove, so its check is turned off:

```sh
REACH_DOCKER=0 ../../reach sol index.rsh --companion-check off
```

## Test

`foundry-test/run.sh` runs the emitted contracts under Foundry's `forge` (skipped when `forge` is not installed):

```sh
./foundry-test/run.sh
```

After each attack, the tests use the contract to its end, and count what it paid.
`verified-atomic-swap` and `verified-secured-loan` use the same tokens in their tests.
