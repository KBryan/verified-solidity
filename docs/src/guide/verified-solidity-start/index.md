# {#guide-verified-solidity-start} Getting started with verified Solidity

This guide takes you from a fresh machine to a verified escrow contract written in [Verum](##guide-verum), with its Solidity, ABI and verification report.
It also explains when this tool is worth using instead of writing Solidity directly, and what it does not prove.

For the reference material on `reach sol`, see [Verified Solidity output](##guide-verified-solidity).
For calling hand-written Solidity from a verified program, see [the interop guide](##guide-verified-solidity-interop).
For more complete contracts (tokens, games, DeFi and a name registry), see [Verified Solidity examples](##guide-verified-solidity-examples).
For the Verum language itself, see [Verum](##guide-verum).

## Why use this instead of writing Solidity?

`solc` compiles whatever you write, and it proves nothing about what your contract does unless you write a specification and run its SMTChecker yourself.
Here you write the contract in Verum (or in Reach, the language Verum lowers to), and the compiler emits Solidity only after Z3 has proved a fixed set of properties about it:

+ **Token linearity.** Funds are neither created nor lost, and the contract's balance is zero when the program ends.
+ **Balance sufficiency.** Every transfer is covered by the balance the contract holds at that point.
+ **Assertions under dishonest participants.** Every `assert` holds, whether or not the participants behave as the frontend intends.
+ **Arithmetic safety.** In every Verum program, and in Reach under `reach sol`, every addition, subtraction, multiplication, division and modulus is proved free of overflow, underflow and division by zero.

If any proof fails, the compile exits nonzero, prints a counterexample, and writes no Solidity.
The `verify.json` report records what was proved and what was assumed, so a CI pipeline can refuse to deploy anything unverified.
These properties come by default: you do not write a specification, and you do not need a verification engineer to tune a solver.

### When it is a good fit

Contracts that are state machines over money: escrows, auctions, vaults, swaps, crowdfunding and simple tokens.
For these, "funds cannot be over-withdrawn, created or stuck in an unaccounted state" is the property that matters, and it is exactly what Reach proves.

### When it is not

+ **You have to write Verum or Reach.** The program is a sequence of steps; it is not a free-form Solidity contract, and existing `.sol` files cannot be imported as the main program.
+ **Cryptography is assumed, not proved.** `digest`, `sha256` and `keccak256` are uninterpreted functions to the verifier: it knows that equal inputs give equal outputs, and nothing else, so not that they resist collisions.
  A call to another contract through `remote` or `Contract.rawCall`, or a read with `Contract.evmRead`, returns a value the verifier treats as arbitrary.
  Each such call is listed in `vr_assumptions` in `verify.json`; uses of the hash functions are not.
  A signature check done by another contract or a precompile is therefore a trust boundary, not a theorem.
+ **No `while` loops inside one transaction.** A `while` loop needs a publication on every iteration, so each iteration is its own transaction.
  A `map`, `reduce` or `forEach` over `Array.range(n)` compiles to a loop within one transaction when its body only computes values, makes claims such as `check`, writes to a `Map` or emits events.
  A body with other effects, such as a transfer or a remote call, is unrolled, so walks that make them must have a fixed depth.
+ **Maps are summarised only through loop invariants.** An invariant can state a property of every value in a `Map` but cannot relate two entries to each other.
+ **The output target is fixed.** The emitted code targets solc 0.8.26 with `evmVersion: paris`. Companion contracts that need a newer compiler are rejected; one that needs newer opcodes (for example `mcopy`) must [name its EVM version](##guide-verified-solidity-interop-evm).
  Your own program can still read from newer precompiles and with newer opcodes, through [`Contract.evmRead`](##guide-verum-evm); opcodes that change state are refused.
+ **Liveness is not proved.** Verification shows funds are accounted for, not that a party who goes silent cannot lock them in. Use timeouts for that; see [Non-participation](##guide-timeout).
+ **Gas has not been benchmarked** against hand-written equivalents.

If those limits rule your contract out, a good Foundry invariant test suite, or a dedicated Solidity verifier, is the better tool.

## Set up

On Linux (x86-64) and macOS (Apple silicon), install a release:

```cmd
$ curl -fsSLO https://github.com/KBryan/verified-solidity/releases/latest/download/install.sh
$ sh install.sh
```

It installs `verumc`, the compiler.
`verumc --sol` emits verified Solidity.
It also downloads the z3 and solc that this version is tested with, and keeps them for itself, so they do not replace any that you have.
Every file is compared with a checksum before it is used, and the script never asks for `sudo`.
If it prints an `export PATH` line, add that line to `~/.zshrc` or your shell's profile, and open a new terminal.

Check that it works:

```cmd
$ verumc --version
```

+ On Linux, you need glibc 2.35 or later, as in Ubuntu 22.04 and Debian 12, and `curl` and `unzip`.
+ On a Mac, you need macOS 15 or later.
  Use `curl` as above: macOS blocks the compiler if you download its archive with a browser, because it is not signed with an Apple certificate.
+ On anything else, [build from source](##guide-verified-solidity-start-source).
+ To see where a file of a release was built, run `gh attestation verify FILE --repo KBryan/verified-solidity`.
+ To uninstall, delete `~/.local/share/verumc` and `~/.local/bin/verumc`.
  Versions up to 0.1.21 were called `reachc`: delete `~/.local/share/reachc`, `~/.local/bin/reachc` and `~/.local/bin/reach-sol`.

**Watch the [releases](https://github.com/KBryan/verified-solidity/releases).**
The compiler does not look for updates, and a release can fix a mistake that let it prove something false.
`vr_compiler` in each `verify.json` says which version made it.

You can now skip to [your first contract](##guide-verified-solidity-start-first).

## {#guide-verified-solidity-start-source} Build from source

You need this only to change the compiler, to use `reach run`, or for a system without a release.
The path below is the one that works on macOS (Apple silicon).
On Linux, use your package manager for the same tools and the matching z3 and solc release binaries.

### 1. Install the build tools

```cmd
$ brew install haskell-stack bash wget
```

+ `haskell-stack` builds the compiler; it downloads GHC 9.6.7 on first use.
+ `bash` 5 is needed by `mo`, the template tool `make expand` uses. macOS ships bash 3.2, which makes `mo` crash and leaves `hs/src/Reach/Version.hs` empty.
+ `wget` is used by `make expand` to fetch OpenZeppelin 4.5.0.

You do not need Docker, Node.js, or the Algorand `goal` tool for the verified-Solidity path.

### 2. Install the pinned z3, solc and mo

The versions in the repository's `DEPS` file matter: Homebrew's `z3` and `solidity` formulas install whatever is current, not the pinned versions.

```cmd
$ . /path/to/verified-solidity/DEPS
$ mkdir -p ~/.local/opt ~/.local/bin && cd ~/.local/opt
$ curl -fsSLO https://github.com/Z3Prover/z3/releases/download/z3-4.12.5/z3-4.12.5-arm64-osx-11.0.zip
$ echo "$Z3_MACOS_ARM64_SHA256  z3-4.12.5-arm64-osx-11.0.zip" | shasum -a 256 -c - && unzip -q z3-4.12.5-arm64-osx-11.0.zip \
    && ln -sf ~/.local/opt/z3-4.12.5-arm64-osx-11.0/bin/z3 ~/.local/bin/z3
$ curl -fsSL -o solc https://github.com/ethereum/solidity/releases/download/v0.8.26/solc-macos
$ echo "$SOLC_MACOS_SHA256  solc" | shasum -a 256 -c - && chmod +x solc && mv solc ~/.local/bin/solc
$ curl -fsSL -o mo "$MO_URL"
$ echo "$MO_SHA256  mo" | shasum -a 256 -c - && chmod +x mo && mv mo ~/.local/bin/mo
$ export PATH="$(brew --prefix)/bin:$HOME/.local/bin:$PATH"
```

Replace `/path/to/verified-solidity` with the path to your clone of the repository; the rest of this guide uses the same placeholder.
Each file is compared with its checksum in `DEPS`, so you get the version the repository was tested with.
If a checksum does not match, `shasum` prints `FAILED` and that tool is not installed: stop there, and do not use the file.
On Linux, use `sha256sum -c -` instead of `shasum -a 256 -c -`, with `solc-static-linux` and `SOLC_LINUX_SHA256`, and `z3-4.12.5-x64-glibc-2.35.zip` and `Z3_LINUX_X64_SHA256`.
On Intel Macs, use `z3-4.12.5-x64-osx-11.7.10.zip` and `Z3_MACOS_X64_SHA256` instead; `solc-macos` is a universal binary.
`$(brew --prefix)/bin` is `/opt/homebrew/bin` on Apple silicon and `/usr/local/bin` on Intel. It must come ahead of `/bin` so that `mo` finds bash 5 instead of the system's bash 3.2.
The `export` lasts only for the current shell: add the same line to `~/.zshrc` (or your shell's profile) to keep it.

Check the versions:

```cmd
$ z3 --version
Z3 version 4.12.5 - 64 bit
$ solc --version
solc, the solidity compiler commandline interface
Version: 0.8.26+commit.8a97fa7a.Darwin.appleclang
```

### 3. Build the compiler

From the repository root:

```cmd
$ (cd hs && make expand && make hs-build)
```

The parentheses run the build in `hs/` and leave you at the repository root, where the next step runs.

`make expand` generates `hs/package.yaml`, `hs/src/Reach/Version.hs` and `hs/sol/stdlib.sol`.
If `Version.hs` comes out empty, `mo` ran under the old bash: delete the file, fix your `PATH` and run `make expand` again.
`make hs-build` takes a long time the first time, because stack downloads GHC and builds every dependency.

### 4. Check it works

From the repository root:

```cmd
$ REACH_DOCKER=0 ./reach sol examples/fee-splitter-verum/index.verum
...
Checked 26 theorems; No failures!
```

`REACH_DOCKER=0` makes `./reach` run the compiler you just built instead of a Docker image.
It rebuilds the compiler first if the sources changed.

## {#guide-verified-solidity-start-first} Your first contract: an escrow

Create a directory outside the repository with this `index.verum`.
The same program is in the repository as `examples/escrow-verum`.
It is written in [Verum](##guide-verum), the language this guide recommends for new contracts: a small, functional language that the compiler lowers to Reach and verifies like any Reach program.

```
verum 0.1
// One-shot escrow: examples/verified-escrow in Verum. The Seller deploys
// with a price, a Buyer deposits exactly that price, and then the Buyer
// either releases the funds to the Seller or takes a refund.

protocol main {
  setOptions({ connectors: [ETH] })
  participant Seller {
    price: UInt
    ready: () -> ()
  }
  api Buyer by rule {
    deposit: () -> ()
    settle: (Bool) -> ()
  }

  at Seller { let price = reveal(interact.price) }
  Seller publishes price {
    Seller.interact.ready()
  }

  call Buyer.deposit() allowing true paying price as k1 {
    let buyer = this
    k1(())
  }

  // `allowing` says who may call. The contract enforces it, and the verifier
  // proves that it does.
  call Buyer.settle(release)
    allowing this == buyer
    as k2 {
    if release {
      transfer price to Seller
    } else {
      transfer price to buyer
    }
    k2(())
  }
}
```

A `participant` is an account the program expects to take part, here the deployer.
An `api` becomes an ordinary named contract function, and says who may call it: `by rule` means that each function has its own rule.
`at Seller { ... }` runs on the Seller's own machine, where `reveal` makes its private `price` public, and `Seller publishes price` puts it on chain.
`call ... paying price` requires the caller to send exactly `price`, and `allowing this == buyer` rejects every other caller.
The steps run in order: the contract accepts `Buyer_deposit` only after deployment, and `Buyer_settle` only after the deposit.
The compiler inserts the bookkeeping between steps, such as committing the transaction and ending the program, so it cannot be forgotten.

### Watch verification fail

First, introduce a bug: pay the Seller one wei more than the contract holds.

```
      transfer price + 1 to Seller
```

Compile it (if you built from source, with `REACH_DOCKER=0 /path/to/verified-solidity/reach sol` in place of `verumc --sol`):

```cmd
$ verumc --sol index.verum
```

The compile fails, with exit status 1:

```
Verification failed:
  when ALL participants are honest
  of theorem: assert
  msg: "add overflow"
  at ./index.verum:33:17:application

  // Violation Witness

  const UInt.max = 18446744073709551615;

  const price/146 = "Seller".interact.price;
  //    ^ could = 18446744073709551615
  //      from: ./index.verum:9:7:property binding

  // Theorem Formalization

  const v193 = price/146 <= (UInt.max - 1);
  //    ^ would be false
  assert(v193);

Verification failed:
  when ALL participants are honest
  of theorem: assert
  msg: "balance sufficient for transfer"
  at ./index.verum:33:25:application
...
Checked 18 theorems; 4 failures (and 2 omitted repeats) :'(
```

The errors name the `.verum` file and line, even though the verifier works on the program after it is lowered to Reach.
`verify.json` lists two distinct failures.
The summary line counts more because each theorem is checked twice, once assuming all participants are honest and once assuming none are, and a failure is counted in each mode where it occurs:

+ `add overflow`: `price + 1` overflows when `price` is the largest `UInt`.
  Verum always checks arithmetic, under every compile command.
+ `balance sufficient for transfer`: the contract holds `price` but tries to send `price + 1`.

The witness is a concrete assignment that breaks the theorem: here, a `price` of the largest `UInt` for the first, and `0` for the second.
See [how to read verification failures](##how-to-read-verification-failures) for the full format.

`build/` now contains only `index.main.verify.json`, with `"vr_verified": false`.
No Solidity was written.

### Make it verify

Restore `transfer price to Seller` and compile again:

```
Checked 16 theorems; No failures!
```

`build/` now holds four files:

+ `index.main.sol`: the contract, about 860 lines of Solidity.
+ `index.main.abi.json`: its ABI.
+ `index.main.errors.json`: the message and the line of your program for each number that the contract can revert with.
+ `index.main.verify.json`: the report, with `"vr_verified": true`, `"vr_theoremCount": 14`, `"vr_verifyArithmetic": true` and an empty `vr_assumptions`, because this program calls no other contract.

### What the ABI looks like

The functions you will call from ethers, viem or Foundry are:

| Function | Purpose |
|---|---|
| `constructor((uint256,uint256))` | Deploy. The tuple is `(0, price)`: the first field is a time check that `0` disables, the second is the Seller's published `price`. The deployer becomes the Seller. |
| `Buyer_deposit() payable returns (bool)` | Send exactly `price` wei. The caller becomes the buyer. |
| `Buyer_settle(bool) payable returns (bool)` | `true` pays the Seller, `false` refunds the buyer. Only the buyer may call it. |

The ABI also contains generated functions (`_reachp_1`, `_reachp_2`, `_reachCurrentState`, and others) used by Reach's own JavaScript runtime.
You can ignore them when you call the contract from your own tooling.
API functions are named `<API name>_<function name>`; programs that use only `participant`s get only the generated names, so prefer an `api` for anything you call from Solidity tooling.

When you compile the emitted `.sol` with your own tools, use the same target: `evm_version = "paris"` and solc 0.8.26.
`examples/verified-solidity/foundry-test/run.sh` shows a deployment under Foundry.

### What this escrow does not guarantee

Verification proves that the deposit is paid out exactly once, to the Seller or back to the buyer.
It does not prove that a payout ever happens: if the buyer deposits and never calls `Buyer_settle`, the program never finishes, the Seller is never paid, and the deposit stays in the contract.
A production escrow adds a deadline after which either side can force a settlement, with Verum's `within` clause; `examples/rps-verum` puts a deadline on every move, and [Non-participation](##guide-timeout) explains why.

### For comparison: the same escrow in Solidity

```solidity
// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

contract Escrow {
    address public immutable seller;
    address public buyer;
    uint256 public price;
    enum State { AwaitingDeposit, AwaitingSettle, Done }
    State public state;

    constructor(uint256 _price) { seller = msg.sender; price = _price; }

    function deposit() external payable {
        require(state == State.AwaitingDeposit, "wrong state");
        require(msg.value == price, "wrong amount");
        buyer = msg.sender;
        state = State.AwaitingSettle;
    }

    function settle(bool release) external {
        require(state == State.AwaitingSettle, "wrong state");
        require(msg.sender == buyer, "not buyer");
        state = State.Done;
        (bool sent, ) = payable(release ? seller : buyer).call{value: price}("");
        require(sent, "transfer failed");
    }
}
```

This compiles, and it is probably correct.
The difference is that nothing proves it: a missed state transition or a payout larger than the deposit would compile just as cleanly.
solc 0.8 does guard arithmetic, but at runtime: an overflow reverts the transaction when it happens, which can leave funds stuck in a state no call can get past.
In the Verum version, the step order is the program's structure, and the payout and the absence of overflow are proved before any Solidity exists.

### For comparison: the same escrow in Reach

Verum lowers to Reach, and the same contract written in Reach directly is `examples/verified-escrow`.
It produces the same ABI and checks 13 theorems; Verum's other three are that only the buyer settles, and that this rule refuses some account.
Reach writes out the steps' bookkeeping (`init()`, `commit()`, `exit()`).
Its `.assume` only assumes a condition of an honest caller, so the contract needs its own `check` as well; Verum's `allowing` and `checking` do both:

```reach
'reach 0.1';

// One-shot escrow. The Seller deploys with a price, a Buyer deposits
// exactly that price, and then the Buyer either releases the funds to the
// Seller or takes a refund.
export const main = Reach.App(() => {
  setOptions({ connectors: [ETH] });
  const Seller = Participant('Seller', {
    price: UInt,
    ready: Fun([], Null),
  });
  const Buyer = API('Buyer', {
    deposit: Fun([], Null),
    settle: Fun([Bool], Null),
  });
  init();

  Seller.only(() => {
    const price = declassify(interact.price);
  });
  Seller.publish(price);
  Seller.interact.ready();
  commit();

  const [[], k1] = call(Buyer.deposit).pay(() => price);
  const buyer = this;
  k1(null);
  commit();

  const [[release], k2] = call(Buyer.settle)
    .assume((_) => check(this == buyer, "only the buyer"));
  check(this == buyer, "only the buyer");
  if (release) {
    transfer(price).to(Seller);
  } else {
    transfer(price).to(buyer);
  }
  k2(null);
  commit();
  exit();
});
```

Reach is the layer underneath Verum.
Anything Verum does not cover yet can be written in a `.rsh` module and imported from a `.verum` file.

## Use the report in CI

Fail the pipeline unless everything was proved:

```cmd
$ jq -e '.vr_verified and .vr_verifyArithmetic and .vr_theoremCount > 0' build/index.main.verify.json
```

`jq -e` exits nonzero when the expression is false or a field is missing.

Review `vr_assumptions` as well.
Each entry is a call or read whose result the verifier did not prove, or a payment of a token whose balances it assumed do not overflow.
It marks where your trust in something outside the program begins.
To make the pipeline fail on any unreviewed trust boundary, add `and (.vr_assumptions | length == 0)` to the expression.

For a release build, also compile with `--no-smt-cache` and add `and (.vr_cache.enabled | not)`.
The compiler trusts the solver answers in its cache, so this makes the result independent of who could write there.

## Next steps

+ [Rock, Paper, Scissors in Verum](##tut-verum): a tutorial that builds a game in five verified steps.
+ [Verum](##guide-verum): the language guide, from expressions and data types to protocols, loops, races, views and events.
+ [Verum reference](##guide-verum-reference): every form, type and built-in function in one place.
+ [Programming guide for verified Solidity](##guide-verified-solidity-programming): write your own contract, and learn what the proofs do not cover.
+ [Verified Solidity examples](##guide-verified-solidity-examples): tokens, games, DeFi and a name registry, each verified under `reach sol`.
+ [Verified Solidity output](##guide-verified-solidity): the full reference for `reach sol` and the report format.
+ [Verified Solidity interop](##guide-verified-solidity-interop): call hand-written Solidity from a verified program, with solc's SMTChecker checking the companion.
+ [Non-participation](##guide-timeout): add timeouts so a silent party cannot lock funds.
+ [Loop invariants](##guide-loop-invs): needed as soon as your contract has a `while` or `parallelReduce` loop.
+ [The tutorial](##tut): a longer introduction to Reach, the language underneath Verum.
