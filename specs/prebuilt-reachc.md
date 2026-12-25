# Feature: prebuilt releases of `reachc`

Status on 2026-12-25: **approved**, with the recommendations under [Decisions](#decisions), and **implemented** in #130, #131, #132 and #133.
The text below is the plan as it was approved, so it describes the project before the first release.
This is the last part of item 8 of the plan to close the gaps in Verum.

## Feature Description

Each release has a `reachc` for Linux and one for macOS, built and tested by CI, and a script that installs it with the solvers it needs.

## User Story

As someone who wants to try Verum
I want to install the compiler with one command
So that I can verify a contract without building a Haskell project first

## Problem Statement

There are no releases. The [getting-started guide](../docs/src/guide/verified-solidity-start/index.md) asks a new user to install stack, bash 5, wget, pkg-config, mo, z3 and solc, and then to build the compiler. CI allows for more than 30 minutes when nothing is cached.

CI already builds a Linux `reachc` for every pull request and tests it, then deletes it after 7 days.

## What I tried

I compiled `examples/fee-splitter-verum` with binaries taken out of their build directory, and with z3 and solc as their projects publish them.

| Where | Result |
|---|---|
| Ubuntu 22.04, Ubuntu 24.04, Debian 12 (x86-64, in Docker, without a network) | verified, 26 theorems |
| macOS on Apple silicon, with an empty environment | verified, 26 theorems |
| Fedora 41 | `reachc --version` works; I compiled nothing |
| Ubuntu 20.04 | does not start: it needs glibc 2.34 |

So the binary works on its own: the standard library and the solver's prelude are inside it. It also sends nothing anywhere, because `Report.hs` is a stub.
Compressed, it is about 9 MB for Linux and 15 MB for macOS.

Five things are in the way:

1. **A proof does not say which compiler made it.** `verify.json` names the solver but not `reachc`, and `reachc --version` gives only `0.1.13`. #120 told users to compile again whatever an older compiler had verified. With releases, they need a way to see which proofs those are.
2. **A missing solc looks like a crash.** After "No failures!", the user sees `reachc: solc: createProcess: posix_spawnp: does not exist`.
3. **`reachc` accepts any version of z3 or solc.** Only `scripts/reach-sol` compares them with `DEPS`, and it only warns.
4. **A Mac build runs only on a new enough macOS.** The one I made on this machine asks for macOS 26.
5. **The solvers are downloaded without a checksum**, in CI and in the guide. `DEPS` has checksums only for `mo` and `shellcheck`.

## Solution Statement

### What is released

| File | Contents |
|---|---|
| `reachc-<version>-linux-x86_64.tar.gz` | `bin/reachc`, `bin/reach-sol`, `DEPS`, `LICENSE`, `NOTICE`, licences of what is linked in |
| `reachc-<version>-macos-arm64.tar.gz` | the same |
| `install.sh` | the installer, for this version |
| `SHA256SUMS` | checksums of the files above |

`reach-sol` already looks for `DEPS` one directory above itself, so this layout needs no change to it.
The `reach` command is left out: most of what it does needs Docker images that this project does not publish.

### The installer

1. Finds the platform, and stops with a clear message if there is no build for it.
2. Downloads `reachc`, and z3 and solc from their own projects at the versions in `DEPS`.
3. Compares every file with a SHA-256 before it unpacks or runs it. Those of the solvers are in `DEPS`; that of `reachc` is written into the script by the release job.
4. Installs into `~/.local/share/reachc/<version>`, and puts `reachc` and `reach-sol` in `~/.local/bin`. Those are small wrappers that put this release's solvers first on `PATH`, so that a z3 from Homebrew is not used by accident.
5. Never asks for `sudo`, and changes no shell profile: it prints the line to add.

The solvers are not in our archive. z3 has the MIT licence, but solc has the GPL, and passing it on brings duties that a download from its own project does not.

### Changes to the compiler

A small PR of its own, before the first release:

- `verify.json` gets `vr_compiler`, with the version and the commit. `reachc --version` shows the commit too. It is fixed when the compiler is built, not read from the environment.
- If z3 or solc is missing, `reachc` says which one, which version it needs and how to get it, **before** it verifies.
- If the version is not the pinned one, `reachc` warns.

### How a release is made

1. A pull request changes `VERSION` and the changelog, and is merged.
2. The maintainer pushes a tag for that commit.
3. A new workflow, `release.yml`, checks that the tag matches `VERSION` and is on `main`. It then builds both binaries **without a cache**, so that nothing left by another run gets into a release.
4. It runs the checks below on the exact archives to be published.
5. It makes a **draft** release, with a provenance attestation from GitHub that ties each archive to the commit and the workflow.
6. The maintainer reads the draft and publishes it.

Only the job that makes the draft can write to the repository, and it runs no code from the build. The actions in this workflow are pinned by commit.

### When a release proves something false

This will happen: #120 and #128 each fix such a bug, and both are from 2026-12-25.

- The bug is fixed in a new release, and the changelog says which versions have it.
- The old release stays, so that old proofs can be examined, but its title begins with "Do not use" and its notes link to the fix.
- Users find the affected proofs by `vr_compiler`.

`reachc` does not look for updates, because it should not contact a server. Users have to follow the releases on GitHub, and the guide says so.

## What this does not do

- **It does not prove that a binary matches its source.** The attestation says which workflow built it, not that the compiler or GitHub can be trusted. Reproducible builds would go further, and are not planned here.
- **Windows, Intel Macs, Linux on ARM, and Alpine.** The pinned solc and z3 have no Linux build for ARM, so that one would mean building both. Windows users can try the Linux build under WSL 2; I have not.
- **Homebrew, apt, Docker images and npm.** They can come later and use the same archives.
- **Algorand.** `reachc` calls `goal` for it, which is not installed. `reachc --sol` does not need it.

## Decisions

All six recommendations were approved on 2026-12-25.

| # | Question | Recommendation |
|---|---|---|
| 1 | Which platforms? | **Linux x86-64 and macOS on Apple silicon.** They are the two that I could test |
| 2 | Put z3 and solc in the archive? | **No.** The installer downloads them and checks their checksums |
| 3 | Which version number? | **0.1.14.** The original Reach has tags for 0.1.13, so that number is ambiguous. Not 0.2: the compiler takes the language version from the first two numbers, so programs that begin with `reach 0.1` would be affected |
| 4 | Sign the Mac binary with an Apple certificate? | **Not yet.** It needs a paid Apple developer account. The installer uses `curl`, whose downloads macOS does not quarantine; an archive downloaded with a browser would be blocked at first, and the guide has to say so |
| 5 | Who publishes? | **You, by hand**, from the draft that CI makes |
| 6 | Turn on immutable releases on GitHub? | **Yes.** The files of a published release can then not be replaced. It is a setting of the repository, and off today. Check first that the title and notes can still be edited, which a "Do not use" needs |

## Implementation plan

One pull request each:

1. **Checksums.** Add those of z3 and solc to `DEPS`, and check them in CI and in the guide.
2. **Compiler.** `vr_compiler`, `--version`, and the messages about solvers.
3. **Release.** `release.yml` and `install.sh`, tried with a draft that is not published.
4. **First release.** `VERSION`, the changelog, and the guide, which then starts with the installer and keeps the build from source for contributors.

**#128 has to be merged before the first release**, or that release would contain two known security bugs.

## Testing

On the archives, before the draft is made:

- The whole Haskell test suite runs on the Linux binary, as it does today.
- `check-verum-playground.sh` and `check-verified-examples.sh` run on both. **This would be the first time that CI tests macOS.**
- The installer runs on a clean Ubuntu 22.04, Ubuntu 24.04, Debian 12 and macOS. Then a program that is right must verify, and one that is wrong must be refused without any Solidity.
- One example with a companion contract runs on each, because there solc itself uses z3, on Linux as a library that has to be found.
- The installer must refuse a file with one changed byte, and an unknown platform.
- The oldest macOS that the binary asks for is read from the file, and compared with what the guide says.

## Risks

| Risk | What limits it |
|---|---|
| Someone who can push a tag can start a release | It stays a draft until the maintainer publishes it |
| z3 or solc removes or replaces a file | The checksum fails, and the installer stops |
| A solver gives other answers on macOS than on Linux | The checks run on both, with the same version of z3 |
| GMP, which is in the Mac binary, has the LGPL | Its licence goes in the archive, and the source and build instructions are public. **I am not a lawyer; this needs a second look** |
| A cold build takes longer than a runner allows | Tried in step 3, before anything is announced |

## Acceptance criteria

- [ ] On a clean machine of each platform, one command installs everything, and the first contract in the guide verifies.
- [ ] Every downloaded file is compared with a checksum before it is used.
- [ ] `verify.json` and `reachc --version` name the version and the commit.
- [ ] A missing solver gives a message that says what to do.
- [ ] `gh attestation verify` accepts each archive.
- [ ] Nothing is published without the maintainer.
