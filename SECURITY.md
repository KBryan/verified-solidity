# Security policy

`verumc` decides whether a smart contract is reported as verified, and writes the contract.
A mistake in it can cost people money, so please tell us about it privately first.

**Do not hold real assets on mainnet with this yet.**
Nobody independent has reviewed the compiler: see [what is known about mainnet](research/verum/mainnet/README.md).

## Report a vulnerability

Use [**Report a vulnerability**](https://github.com/KBryan/verified-solidity/security/advisories/new) on GitHub.
Only you and the maintainers can read the report.
Do not open a public issue, pull request or discussion about it.

Please include:

- the output of `verumc --version`, and your system;
- the smallest `.verum` or `.rsh` program that shows the problem, and the command that you ran;
- what you expected, and what happened: for a contract, the calls that show it on a local chain;
- `verify.json`, if there is one;
- whether a deployed contract is affected. **Do not test on a contract that holds other people's money.**

Leave out private keys and other secrets.
A report without all of this is still welcome.

## What happens then

| | Within |
|---|---|
| We confirm that we got the report | 3 days |
| We say whether we can reproduce it, and how serious we think it is | 10 days |

These are goals of a small project, not guarantees.
How long a correction takes depends on the problem, and we tell you what we expect.

We agree with you on when to publish.
When a release corrects the problem, we publish an advisory that says who is affected and how to check a contract, and we name you if you want.
**A new release does not change contracts that are already deployed**, so an advisory matters even after the correction.

There is no bug bounty.

## Supported versions

Only the [newest release](https://github.com/KBryan/verified-solidity/releases/latest) gets corrections.
Earlier versions have known mistakes, some of which let the verifier accept a false claim: the [changelog](docs/src/changelog/index.md) lists them.
`vr_compiler` in `verify.json` says which version made a contract.
The compiler does not look for updates, so watch the releases of this repository.

The Docker images and packages of the original Reach are not made here, and get no corrections from us.

## What counts as a vulnerability

The first two are the most serious, on Ethereum and on Algorand:

1. **A false claim verifies.**
   The compiler reports success, but an assertion, an invariant or [another property that it says it proves](docs/src/guide/verum-guarantees/index.md) can be broken.
2. **The output differs from the program that was verified.**
   The Solidity, the bytecode or the TEAL does something else than the program, even if every proof is right.

These count too:

- `verify.json` says something false, or leaves out an assumption that the proof relies on.
- A failed compile leaves Solidity that looks verified, or ends with success.
- A program gets around a rule of Verum, such as `--verum-only`, or that every `api` says who may call it.
- Compiling a program that you did not write runs code on your computer, or writes files outside of the output folder.
- The installer accepts a file with the wrong checksum, or a release has a file that its workflow did not build.
- The JavaScript standard library reveals a key, or signs something else than it was asked to.

If you are not sure, report it privately.

## What does not

These are [documented limits](docs/src/guide/verum-guarantees/index.md), and not vulnerabilities in the compiler.
They can still be serious in your contract:

- front-running, and a block producer's choice of time or order;
- a recipient that refuses a payment, and so blocks a step;
- money that stays because someone never acts;
- a program that names the wrong account, or lets anyone call a function;
- a rule that the author did not state;
- a token or another contract that does not behave as declared.

A page here that hides or denies one of these limits is a mistake too: report that as an ordinary issue.

These are ordinary issues as well:

- a true claim that the verifier refuses or cannot decide;
- a crash, or a compile that takes too long, that leaves nothing that looks verified.

A bug in Z3 or `solc` belongs to that project, but tell us too if it makes one of our results wrong.
