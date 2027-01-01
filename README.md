# verified-solidity

Write a smart contract once, get **formally verified Solidity** out.

Contracts are written in **[Verum](docs/src/guide/verum/index.md)** (`.verum`),
a small, functional language: everything is an expression and every value is
immutable, protocol steps are syntax, `match` is exhaustive, type annotations
and refinement types are checked, and arithmetic overflow, underflow and
division by zero are proved impossible on every compile.

## Start in fifteen minutes

This installs the compiler and Foundry, and makes a small contract whose tests pass.
You need Linux on x86-64 (glibc 2.35 or later) or macOS 15 or later on Apple silicon.
On Ubuntu or Debian, first run `sudo apt install curl git unzip jq`.

<!-- quick-start -->
```sh
# Foundry, which runs the tests
curl -fsSL https://foundry.paradigm.xyz | bash
~/.foundry/bin/foundryup
# verumc, the Verum compiler, with the z3 and solc that it needs
curl -fsSLO https://github.com/KBryan/verified-solidity/releases/latest/download/install.sh
sh install.sh
export PATH="$HOME/.local/bin:$HOME/.foundry/bin:$PATH"
# This project
git clone --depth 1 https://github.com/KBryan/verified-solidity.git
cp -R verified-solidity/starter my-contract
cd my-contract
./check.sh
```

**Do not hold real assets on mainnet with this yet**: nobody independent has [reviewed the compiler](research/verum/mainnet/README.md).

Then read [what you made](starter/README.md), with a mistake that the compiler stops and one that it does not, and learn the language on the website: **[Learn Verum](https://kbryan.github.io/verified-solidity/)**.
Add the `export` line to your shell's profile too, such as `~/.zshrc`.

## What this is

This is an actively maintained, independent continuation of the
[Reach](https://github.com/reach-sh/reach-lang) language and verifying compiler
(Apache-2.0; see `LICENSE` and `NOTICE`), with a modernized toolchain
(solc 0.8.26, z3 4.12.5, GHC 9.6.7) and a first-class **verified-Solidity
output mode**: the compiler runs Z3-based formal verification (token
linearity, balance sufficiency, assertion honesty under both honest and
dishonest participant models, and — always in verified-Solidity mode —
arithmetic overflow, underflow, and division by zero) on every compile and — only if
verification succeeds — emits a self-contained `.sol` file, its ABI, and a
machine-readable verification report that drop into standard Ethereum tooling
(Foundry, Hardhat, ethers, viem). No Docker, no JS runtime, no Algorand
toolchain required for this path.

To compile a program of your own, run `verumc --sol index.verum`.
It writes `index.main.sol`, `index.main.abi.json`, `index.main.errors.json` and
`index.main.verify.json` to `build/`.

If verification fails, the compile exits nonzero with a counterexample witness
and emits no Solidity — verified-or-absent by construction. See
[the list of examples](docs/src/guide/verified-solidity-examples/index.md) for
Verum contracts to start from (escrows, auctions, a token vault, a treasury, a
sale and games),
`docs/src/guide/verified-solidity/` for the output format, and
`specs/verified-solidity-compiler.md` and `specs/verum-functional-language.md`
for the design.

## What "verified" does not mean

Verified means that specific claims were proved, not that the contract is safe.

- **Who may act is up to you.** A contract that lets anyone withdraw can still verify. In Verum, every `api` says who may call it, as in `api Owner by Merchant`: review those lines first. In a Reach program, write a `check` to enforce each rule, and an `assert` so that the verifier notices if the check is missing.
- **Getting the money out is not proved.** A contract can lock funds if someone goes silent. Use `within`, and test withdrawals.
- **Ordering and timing are outside the proof.** This includes front-running and a block producer's choice of time.
- **Other contracts and tokens are trusted.** `vr_assumptions` in `verify.json` lists the calls and token payments that the proof relies on.
- **The tools are trusted.** The proof is about the program. Its translation to Solidity is tested, not proved.

See [What Verum guarantees](docs/src/guide/verum-guarantees/index.md).

If a false claim verifies, or the output differs from the verified program, [report it privately](SECURITY.md).

An experiment, [`verum-hunt`](docs/src/guide/verum-hunt/index.md), looks for bugs in contracts that are already deployed, by comparing them with a proved Verum program.
It found 5 of 19 known mistakes in contracts that others chose, so do not use it to decide that a contract is safe.

**New here?** Start with
[the getting-started guide](docs/src/guide/verified-solidity-start/index.md):
installing a release or building from source, a first Verum contract from failing
verification to emitted Solidity, and when this tool is (and is not) a better
choice than writing Solidity directly. Then read
[the Verum guide](docs/src/guide/verum/index.md).

Verum lowers to Reach, so Reach `.rsh` programs compile through the same
verifier, and anything Verum does not cover yet can be written in an `.rsh`
module and imported from a `.verum` file.

The full Reach platform (JS runtime, Algorand backend, dockerized devnets,
~255 example DApps) remains in-tree and functional.

# Development

If you want to work on the Reach compiler, you'll need:
- stack v2.15 or newer (the resolver targets GHC 9.6)
- `z3`
- `solc`
- [`goal`](https://github.com/algorand/go-algorand) OR link [`goal-devnet`](scripts/goal-devnet) to `goal` in your `PATH`
- `mo`

The versions of our dependencies are specified in [`DEPS`](DEPS).

Run the `mo` commands below from the root of your clone: they read its pinned URL and checksum from `DEPS`.

Installation on macOS (for pinned versions of z3, solc and mo, and the extra
tools the build needs, see the setup section of
[the getting-started guide](docs/src/guide/verified-solidity-start/index.md)):
```
$ brew tap ethereum/ethereum
$ brew install haskell-stack z3 solidity
$ . ./DEPS && curl -fsSL "$MO_URL" -o mo && echo "$MO_SHA256  mo" | shasum -a 256 -c - && chmod +x mo && sudo mv mo /usr/local/bin/
```

Installation on Ubuntu:
```
$ sudo apt update
$ sudo apt install z3
$ sudo snap install solc
$ curl -sSL https://get.haskellstack.org/ | sh
$ . ./DEPS && curl -fsSL "$MO_URL" -o mo && echo "$MO_SHA256  mo" | sha256sum -c - && chmod +x mo && sudo mv mo /usr/local/bin/
```

These instructions may not install the exactly correct versions, and that may
matter. If it does, consult `hs/Dockerfile.reachc` to learn how to get specific
versions.

The source code is in the `hs` directory.
