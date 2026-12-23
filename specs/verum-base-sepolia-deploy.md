# Feature: Deploy a Verum contract to Base Sepolia

## Feature Description
Add one command that takes a Verum program, verifies it, and deploys the emitted Solidity to Base Sepolia (chain 84532).
The first contract deployed is `examples/verum/01-hello/index.verum`.
After deployment the command checks that the code on chain is the code that was built, reads the greeting, and answers the one wave the program allows.
The result is recorded as evidence that a verified Verum contract runs on a public chain, not only on Foundry's simulated EVM.

## User Story
As a Verum contract author
I want to deploy a verified contract to Base Sepolia with one command
So that I can see it work on a public network without handling keys or generated ABIs by hand

## Problem Statement
The repository compiles Verum to verified Solidity and tests it under Foundry, but nothing deploys to a public network.
The programming guide says "Deploy to a testnet, read every `View`, and take every path to `exit()`" without showing how.

Three facts were found while planning (2026-12-22), with read-only calls:

1. **`AA_SEPOLIA_RPC_URL` is not a Base RPC.**
   It answers chain ID 11155111, Ethereum Sepolia (Infura).
   Using it as is would deploy to the wrong chain.
2. **The deployer has no ETH on Base Sepolia.**
   It holds about 4.44 ETH on Ethereum Sepolia, and 0 ETH with nonce 0 on Base Sepolia.
   Some must be bridged first.
3. **Both variables are in the untracked `.env`**, not exported in the shell.

## Solution Statement
A small shell driver, `scripts/verum-testnet.sh`, with four subcommands, and one Foundry script file that signs:

| Subcommand | Chain | Effect |
|---|---|---|
| `fund` | Ethereum Sepolia | Bridges a fixed 0.01 ETH to the deployer's own address on Base Sepolia |
| `deploy SRC` | Base Sepolia | Verifies `SRC`, gates on `verify.json`, builds, deploys, compares the code on chain |
| `verify SRC ADDRESS` | Base Sepolia | Checks that the contract runs the code `SRC` builds; publishes the generated Solidity on Basescan |
| `wave ADDRESS` | Base Sepolia | Hello only: reads the greeting, calls `Guest_wave()`, expects 42 |

Every subcommand is a dry run (a Foundry simulation against the live chain) unless `--broadcast` is given.

This approach was rehearsed on local chains with Anvil's public development key:
the deployment succeeded, the code on chain equalled the built code, the wave returned 42, a second wave was refused, both wrong-chain cases were refused before any transaction, and the bridge call succeeded on a fork of Ethereum Sepolia.
Nothing has been sent to a public chain.

## Relevant Files
Use these files to implement the feature:

- `examples/verum/01-hello/index.verum`: the contract to deploy. It is used unchanged.
- `scripts/reach-sol`: verifies a program and emits `.sol`, `.abi.json` and `.verify.json`. The driver calls it.
- `scripts/check-verum-playground.sh`: the pattern to follow for finding `reachc`, using a temporary directory and writing `foundry.toml`. It copies only `foundry-test/test`, so a new `foundry-test/script` directory does not affect it.
- `examples/verum/foundry-test/test/Playground.t.sol`: `HelloTest` shows the constructor encoding (`abi.encode(0)`), the calls and the minimal `Vm` interface (no `forge-std`).
- `hs/src/Reach/Connector/ETH_solc.hs`: read only. It pins `evmVersion: paris`, which the build must match.
- `DEPS`: read only. The solc pin comes from here.
- `docs/src/guide/verified-solidity-programming/index.md`: "Build and deploy", step 5, should point to the command.
- `examples/verum/README.md`: the playground's documentation.
- `research/verum/README.md`, `research/verum/evidence/`: where recorded evidence goes.
- `.github/workflows/ci.yml`: the `verified-solidity` job already has `reachc`, `z3`, `solc` and Foundry.
- `AGENTS.md`, `manifest.yml`: the lists of commands and environment variables.
- `docs/src/changelog/index.md`: changelog entry.

### New Files
- `scripts/verum-testnet.sh`: the driver.
- `examples/verum/foundry-test/script/Testnet.s.sol`: contracts `Fund`, `Deploy` and `Wave`.
- `scripts/check-verum-testnet.sh`: tests the driver on a local Anvil chain, with no network or real key.
- `research/verum/evidence/base-sepolia-hello/README.md`: the record of the real deployment.

## Contract
**Risk**: R3. The command signs with a private key and moves ETH, and it is a deployment boundary. The worst consequence is a leaked key, or a transaction sent to the wrong chain or address. The repository rates `examples/` and `docs/` Low and does not rate `scripts/verum-testnet.sh`; the tier is raised because of the key. No High-rated path changes.

**Invariants**:
- **I1** No transaction is signed for any chain other than 84532 (`deploy`, `wave`) or 11155111 (`fund`). The driver asks the RPC for its chain ID before it runs a script, and the Solidity script checks `block.chainid` before `startBroadcast`. The second check is not enough alone: `FOUNDRY_CHAIN_ID` overrides `block.chainid`, so the driver also clears Foundry settings inherited from the caller.
- **I2** Nothing is deployed unless this run's `verify.json` says it is verified. An old `build/` directory is never used.
- **I3** Without `--broadcast`, no transaction is sent and the deployer's nonce does not change.
- **I4** The private key never appears in command arguments, output, or files. The Ethereum Sepolia RPC URL contains an API key and is treated the same way.
- **I5** `fund` sends exactly 0.01 ETH, only to the signer's own address, and only through the bridge named in Notes.
- **I6** Success is reported only when the receipt succeeded and the code on chain equals the built runtime code.

- **I7** `verify` publishes source only with `--broadcast`, only to Basescan, and only when the code on chain equals the code built from a program that verified in the same run. It needs no private key, and treats `ETHERSCAN_API_KEY` as I4 treats the key.

**Refusals** (each before any transaction):
- **R1** A wrong chain ID: the script reverts.
- **R2** A missing or malformed variable: exit 1, naming the variable and never its value.
- **R3** A program that fails verification: exit nonzero, and the build is not attempted.
- **R4** A constructor that takes anything other than the single `(uint256)` time argument, or a program with more or fewer than one app: exit 1 with an explanation. Hello needs only `(0)`; other programs need values the command cannot guess.
- **R5** A deployer balance of zero on Base Sepolia: exit 1, suggesting `fund`.
- **R6** A pending transaction from the deployer (pending nonce differs from latest nonce): exit 1, so a retry after a timeout does not deploy twice.
- **R7** `wave` on an address with no code, or whose greeting is not `Hello, Verum`: the script reverts.
- **R8** `fund` when the Base Sepolia balance is already 0.005 ETH or more: exit 0 with "already funded".

**Failure behaviour**:
- If the RPC fails before sending, nothing has changed and the command can be run again.
- If it fails after sending, the command exits nonzero and prints the transaction hash if there is one. R6 stops a second deployment while the first is pending. A mined but unreported deployment can be found from the deployer's nonce; deploying again costs a few thousandths of a cent of test ETH and harms nothing.
- `fund` waits up to 10 minutes for the deposit. On timeout it says the deposit is still in flight and exits nonzero. Running it again early could bridge another 0.01 ETH to the same owner; none is lost.
- `wave` can succeed only once per deployment. Afterwards the program has ended, and both the view and the API revert (`ReachError(7)`, `ReachError(11)`). This is the program's design, not a failure.

**Simpler alternative rejected**: documenting `forge create` and `cast send` commands. Both take a raw key only as `--private-key`, which shows it to other processes and in shell history (I4), and neither checks the chain or the verification report. An encrypted Foundry keystore would avoid that, but the request is to use `AA_DEPLOYER_KEY`. The JavaScript runtime in `js/stdlib` can also deploy, but needs Docker and is a High-risk path.

## Implementation Plan
### Phase 1: Foundation
Write `Testnet.s.sol`, with the chain guards at the point of signing.

### Phase 2: Core Implementation
Write the driver around it, then the local test that attacks the invariants.

### Phase 3: Integration
Add the test to CI, document the command, then fund, deploy and wave on the public testnet and record the result.

## Step by Step Tasks
IMPORTANT: Execute every step in order, top to bottom.

### 1. Write the Foundry script
- Create `examples/verum/foundry-test/script/Testnet.s.sol`, declaring its own minimal `Vm` interface as `Playground.t.sol` does.
- `Deploy`: require chain 84532; take the creation code from `vm.getCode("app.sol:ReachContract")`; append `abi.encode(uint256(0))`; create it between `vm.startBroadcast(vm.envUint("AA_DEPLOYER_KEY"))` and `vm.stopBroadcast()`; require a nonzero address.
- `Wave`: require chain 84532; read the address from `VERUM_APP`; require code and the exact greeting; call `Guest_wave()`; require 42.
- `Fund`: require chain 11155111; require the bridge's `OTHER_BRIDGE()` to be `0x4200000000000000000000000000000000000010`; call `bridgeETHTo{value: 0.01 ether}(vm.addr(key), 200000, "")`.
- Do not import the emitted contract: its struct names change when a program changes.

### 2. Write the driver
- Create `scripts/verum-testnet.sh` (POSIX `sh`, `set -eu`, usage text, a style like `reach-sol`).
- Read `AA_DEPLOYER_KEY`, `AA_SEPOLIA_RPC_URL` and the optional `BASE_SEPOLIA_RPC_URL` (default `https://sepolia.base.org`) from the environment, then from `.env`. Extract only these names; do not `source` the file. Check that the key is 32 bytes of hex.
- Never use `set -x`. Filter URLs out of every error that `forge` or `cast` prints.
- Work in a `mktemp -d` directory with mode 700 and remove it on exit. Foundry writes the RPC URL to its `cache/` directory, so it must not run in the repository.
- Write `foundry.toml` with `evm_version = "paris"`, `via_ir = true`, `optimizer = true`, the solc version from `DEPS`, and `[rpc_endpoints]` entries of the form `"${BASE_SEPOLIA_RPC_URL}"`. Pass only the alias to `--rpc-url`. `forge script` ignores `ETH_RPC_URL`, and silently uses a local chain instead; `cast` does honour it, so use it there.
- `deploy`: run `scripts/reach-sol` into the temporary directory; require `vr_verified`, `vr_verifyArithmetic`, `vr_theoremCount > 0` and no `vr_assumptions`; apply R4 to the ABI; apply R5 and R6; copy the contract to `src/app.sol`; run the script.
- After a broadcast, read the address and transaction hash from Foundry's `run-latest.json`, check the receipt, and compare `cast code` with the built `deployedBytecode`. Print the address, the transaction, the block, the theorem count and the `https://sepolia.basescan.org` link.
- `fund`: apply R8, run `Fund`, then poll the Base Sepolia balance every 10 seconds for up to 10 minutes.
- `wave`: run `Wave` and print the greeting, the answer and the transaction.

### 3. Test the driver locally
- Create `scripts/check-verum-testnet.sh`. It starts Anvil with `--chain-id 84532` on a free port, sets `BASE_SEPOLIA_RPC_URL` to it and `AA_DEPLOYER_KEY` to Anvil's public development key, and stops Anvil on exit.
- Cover the success path and every case under Negative Cases.
- Run cases that do not share a chain or an account at the same time, each with its own Anvil. Aim for under a minute.
- Skip with a notice if Foundry is missing, as the playground check does.

### 4. Add the test to CI
- Add a step after "Check the Verum playground" in the `verified-solidity` job, with the same `if:` and `FOUNDRY_SOLC_VERSION`.
- CI gets no secrets and never contacts a public chain.

### 5. Document the command
- `examples/verum/README.md`: a "Deploying to a testnet" section with the three commands, the variables, the dry-run default, and the fact that Hello answers one wave and then ends.
- `docs/src/guide/verified-solidity-programming/index.md`: link step 5 to it.
- `AGENTS.md` and `manifest.yml`: add the scripts and the three variables. State that `AA_SEPOLIA_RPC_URL` is Ethereum Sepolia.
- `docs/src/changelog/index.md`: an entry under `0.1.13-rc.4`.
- One sentence per line.

### 6. Validate before using the real key
- Run the `Validation Commands` up to the public testnet.
- Have someone other than the author review `Testnet.s.sol` and the driver, as R3 requires.
- Run `fund` and `deploy` as dry runs with the real configuration. The `deploy` dry run stops at R5 until the bridge deposit arrives.

### 7. Deploy to Base Sepolia and record it
- `fund --broadcast`, `deploy ... --broadcast`, then read the greeting **before** `wave ... --broadcast`, because the view stops working afterwards.
- Write `research/verum/evidence/base-sepolia-hello/README.md`: date, commit, tool versions, theorem count, contract address, transaction hashes, gas used, SHA-256 of the emitted `.sol`, the greeting and answer, and the refused second wave. Include no RPC URL or key.
- Link it from `research/verum/README.md`.

### 8. Run the validation commands
- Run everything under `Validation Commands` once more on the final tree.

## Testing Strategy
### Unit Tests
None separately: the driver has no logic worth isolating from Foundry. `HelloTest` already covers the contract's behaviour.

### Integration Tests
`scripts/check-verum-testnet.sh` runs the real driver against a local chain: dry run, deployment, code comparison, wave.

### Negative Cases
| Covers | Try | Expect |
|---|---|---|
| I1, R1 | `deploy --broadcast` and `wave --broadcast` with Anvil on chain 11155111; `fund --broadcast` with `AA_SEPOLIA_RPC_URL` on chain 84532 | Nonzero exit; nonce unchanged |
| I2, R3 | `deploy examples/verum/01-hello/rejected-type.verum --broadcast`, with a valid `.sol` left in `build/` | Nonzero exit; nonce unchanged |
| I3 | `deploy` without `--broadcast` | Exit 0; nonce unchanged |
| I4 | Search all output, and a kept copy of the work directory, for the key; put a fake token in the RPC URL's path and search the output for it; sample `ps` during a run | No match for the key anywhere; no match for the token in output or arguments |
| I5 | Run `Fund` on a fork of Ethereum Sepolia (by hand: it needs the network) | One transaction of 0.01 ETH to the bridge, recipient equal to the signer |
| I6 | Compare against runtime code with one byte changed | Nonzero exit; no success message |
| R2 | Unset key; key that is too short | Exit 1; names the variable; does not print the value |
| R4 | `deploy examples/verum/08-escrow/index.verum` | Exit 1; nonce unchanged |
| R5 | A new random key with no balance | Exit 1; suggests `fund` |
| R6 | Anvil with `--no-mining` and one transaction pending | Exit 1; no second transaction |
| R7 | `wave` on an address with no code; `wave` a second time | Nonzero exit; nonce unchanged |
| R8 | `fund` when the Base balance is above the threshold | Exit 0; no transaction |

### Edge Cases
- `.env` missing, with the variables in the environment; the environment taking priority over `.env`; quoted values.
- The key with and without `0x`.
- The public Base RPC limiting requests: a clear error, not a success.
- A path containing spaces.
- `reachc` not on `PATH`: fall back to `stack exec`, as the playground check does.

## Acceptance Criteria
1. **AC1** `scripts/verum-testnet.sh deploy examples/verum/01-hello/index.verum` without `--broadcast` exits 0 and leaves the deployer's nonce unchanged.
2. **AC2** With `--broadcast`, Hello is on Base Sepolia, and `cast code` at the printed address equals the runtime code built from the verified `.sol`.
3. **AC3** On that contract, `Hello_greeting()` returned `Hello, Verum` before the wave, the wave transaction succeeded and emitted the answer 42, and a second wave is refused.
4. **AC4** Every row under Negative Cases gives the expected result. All but I5 are automated in `scripts/check-verum-testnet.sh`, which passes in CI without secrets.
5. **AC5** Neither the private key nor the Ethereum Sepolia RPC URL appears in the diff, command output, CI logs or the evidence record.
6. **AC6** `scripts/check-verum-playground.sh` still passes, and no file under `hs/`, `js/` or `examples/verum/01-hello/` changed.
7. **AC7** The evidence record has a contract address and transaction hashes that open on `sepolia.basescan.org`, and the documentation gives commands that work as written.

## Validation Commands
Execute every command to validate the feature works correctly with zero regressions.
The local checks do not depend on each other and can run at the same time.

```bash
# Local: no secrets, no public chain
scripts/check-verum-testnet.sh
scripts/check-verum-playground.sh
shellcheck scripts/verum-testnet.sh scripts/check-verum-testnet.sh   # not installed on the planning machine: brew install shellcheck
(cd hs && make expand)
(cd docs && make build)                                              # needs Docker
git diff --exit-code main -- hs js examples/verum/01-hello

# Public testnet: dry runs first
scripts/verum-testnet.sh fund
scripts/verum-testnet.sh fund --broadcast
scripts/verum-testnet.sh deploy examples/verum/01-hello/index.verum
scripts/verum-testnet.sh deploy examples/verum/01-hello/index.verum --broadcast
cast call "$APP" 'Hello_greeting()(bytes12)' --rpc-url https://sepolia.base.org | cast to-ascii   # APP is the printed address
scripts/verum-testnet.sh wave "$APP" --broadcast
scripts/verum-testnet.sh wave "$APP"                                 # must now fail
```

The full `make hs-test` is not needed, because no compiler, golden or example program changes. CI runs its usual suites on the pull request.

## Work Breakdown
**Complexity**: M. 8 steps, 4 new files and 2 subsystems (scripts and the Verum examples), with no migration. The external integration would point to L, but it is one chain reached with an existing tool, and the work does not divide into 6 increments that can ship apart.
**Recommended tickets**: 3
**Project**: Verum on Base Sepolia

| # | Title | Type | Scope | Domain | Priority | Depends On | AC |
|---|---|---|---|---|---|---|---|
| 1 | Add a verified deploy command for Base Sepolia | feature | Steps 1-4: the Foundry script, the driver, its local tests and the CI step | solidity | 2 | — | AC1, AC4, AC5, AC6 |
| 2 | Document deploying a Verum contract to a testnet | chore | Step 5: playground README, guide link, AGENTS.md, manifest and changelog | docs | 3 | 1 | AC7 |
| 3 | Deploy Hello to Base Sepolia and record the evidence | chore | Steps 6-8: review, fund, deploy, wave and the evidence record | devops | 2 | 1 | AC2, AC3, AC5, AC7 |

## Notes
- **Bridge address.** `0xfd0Bf71F60660E2f608ed56e1659C450eB113120`, the L1StandardBridge for Base Sepolia, from Base's contract list (<https://docs.base.org/base-chain/network-information/base-contracts>). It was checked on both chains: its system config names L2 chain 84532, and the bridge on Base Sepolia names it as its peer. Copy it exactly. A similar address recalled from memory had no code, and ETH sent there would have been lost.
- **Cost.** The rehearsal on a fork of Base Sepolia used a 686,000 gas limit, about 0.0000075 ETH before the L1 data fee, so 0.01 ETH covers many deployments. The runtime code is 1,703 bytes.
- **RPC.** Base describes the public endpoint as rate limited and unsuitable for production. It is enough for this; set `BASE_SEPOLIA_RPC_URL` to use another.
- **Key.** Use a key that holds only test funds. `AA_DEPLOYER_KEY` was not checked for funds on any mainnet.
- **Block explorer source verification** was added after the first deployment, as `verify`. It is not part of `deploy`, because publishing source is permanent and so a separate decision.
- **Out of scope**: mainnets, constructor arguments beyond the time argument, other testnets, and deploying from CI.
- **Dependencies**: none new. Foundry is already used; forge and cast 1.10.1 were used in the rehearsal.
- The rehearsal used `forge script` with the key read through `vm.envUint`. Searching its `broadcast/` and `cache/` directories afterwards found no copy of the key, but did find the RPC URL in `cache/`.
