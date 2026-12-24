# stray-ether

Shows which ether a contract accepts from outside its own functions.
A plain send, and a call to a function that does not exist, are refused before, during and after the program.
There are two exceptions, for programs that need them.

| Program | What it does | Accepts ether without data |
|---|---|---|
| `main` | calls another contract, with `withBill`, `bill`, `rawCall` and no bill | while a call that may send ether back runs |
| `early` | makes such a call while it is being deployed | anything during the deployment, then as `main` |
| `quiet` | makes a call without a bill, and no other | never |
| `untracked` | uses `getUntrackedFunds()` | until it ends |

A contract always accepts a call that carries neither ether nor data, except for `untracked` after it has ended.

Two kinds of ether cannot be refused: what is forced in, as by `selfdestruct`, and what arrives before the contract has code.

## Compile

```sh
REACH_DOCKER=0 ../../reach sol index.rsh
```

## Test

`foundry-test/run.sh` runs the emitted contracts under Foundry's `forge` (skipped when `forge` is not installed), with a remote contract that misbehaves:

```sh
./foundry-test/run.sh
```

For each kind of call, the remote contract sends ether back once or twice, with 2,300 gas, through another contract, with data, with a wrong function name, by force, or by calling the program again.
It also compiles and tests `getUntrackedFunds1` and `getUntrackedFunds2`.
