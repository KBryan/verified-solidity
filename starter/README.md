# Your first Verum contract

A tip jar: anyone can pay in, and only the account that deployed it can withdraw.
Copy this folder to start a project of your own.

**Do not hold real assets on mainnet with this yet.**
Nobody independent has reviewed the compiler: see [what is known about mainnet](https://github.com/KBryan/verified-solidity/blob/main/research/verum/mainnet/README.md).

## Install and run

You need Linux on x86-64 (glibc 2.35 or later, as in Ubuntu 22.04) or macOS 15 or later on Apple silicon.
On Ubuntu or Debian, first run `sudo apt install curl git unzip jq`.

<!-- quick-start -->
```sh
# Foundry, which runs the tests
curl -fsSL https://foundry.paradigm.xyz | bash
~/.foundry/bin/foundryup
# reach-sol, the Verum compiler, with the z3 and solc that it needs
curl -fsSLO https://github.com/KBryan/verified-solidity/releases/latest/download/install.sh
sh install.sh
export PATH="$HOME/.local/bin:$HOME/.foundry/bin:$PATH"
# This project
git clone --depth 1 https://github.com/KBryan/verified-solidity.git
cp -R verified-solidity/starter my-contract
cd my-contract
./check.sh
```

`check.sh` does three things, and stops at the first that fails:

1. It compiles `src/TipJar.verum`. The compiler writes Solidity to `build/` only if it proves every claim.
2. It compiles `rejected/NoLimit.verum`, which forgets to limit a withdrawal, and makes sure that it is refused.
3. It runs the Foundry tests on the Solidity, with the same bytecode as in the report.

You will see some warnings:

- `RW0007`, from the Verum compiler, is right: if the owner loses their key, the money stays in the jar forever.
- `solc` warns about the generated Solidity, such as its `selfdestruct`. That is only for a program that ends, and this one never does.
- `foundryup` warns about other copies of `forge` if you already have Foundry.

## See what the compiler stops, and what it does not

**It stops this.** In `src/TipJar.verum`, delete the line with `not that much in the jar`, and run `./check.sh`.
The compiler refuses the program, because the jar could pay more than it holds, and shows amounts for which it would.
They can be odd: the compiler also proves programs for chains with smaller numbers, so `UInt.max` is one possible limit there, and not always 2^256 - 1.

**It does not stop this.** Put the line back, and change `api Admin by Owner` to `api Admin by anyone`.
Now everyone can empty the jar, and **it still verifies**: the compiler cannot know whom you meant.
Only the test `testFuzz_nobodyElseCanWithdraw` notices.

So verified code still needs tests and a review.
The proof also says nothing about front-running, the time of a block, a recipient that refuses a payment, or whether money can ever leave.
See [what Verum guarantees](https://github.com/KBryan/verified-solidity/blob/main/docs/src/guide/verum-guarantees/index.md).

## The files

| | |
|---|---|
| `src/` | Your programs. `check.sh` compiles each one |
| `rejected/` | Programs that must be refused, each with the reason in its `// expect:` line. The reason is the `category` in `out/rejected/NAME/diagnostics.json`; [here is the list](https://github.com/KBryan/verified-solidity/blob/main/docs/src/guide/compiler-diagnostics/index.md) |
| `test/` | Foundry tests of what is not proved |
| `build/TipJar.main.sol` | The contract to deploy. Never edit it: the proof is about the program |
| `build/TipJar.main.verify.json` | What was proved, and in `vr_assumptions` what was assumed |
| `foundry.toml` | The compiler's own settings, so that the tests run the bytecode in the report |
| `.github/workflows/verum.yml` | Runs `check.sh` on GitHub, with a fixed version of the compiler |

## Make it yours

- Amounts are in wei, and there is no `ether` unit: 1 ether is `1_000_000_000_000_000_000`.
- A `view` cannot be set inside a `reduce`. To show a number that changes, set a view before the `reduce` that reads a `Map`: it always shows the current entry, as in [this auction](https://github.com/KBryan/verified-solidity/blob/main/examples/verum/14-pull-auction/index.verum).
- State what must hold with `assert` and `invariant`, and add a program to `rejected/` that breaks it.

Before you change the contract, decide who may call each function and who gets paid, and write a test for both.

To learn the language, read [Learn Verum](https://kbryan.github.io/verified-solidity/).
**Watch the [releases](https://github.com/KBryan/verified-solidity/releases)**: the compiler does not look for updates, and it has accepted false claims before.
