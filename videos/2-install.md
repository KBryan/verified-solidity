# Video 2: Install the compiler

**Length:** about 3 minutes.
**The one idea:** one script installs everything you need.

## 1. What you need

**Screen:** text card: "macOS 15 or later, Apple silicon" and "Linux x86-64, glibc 2.35 or later (Ubuntu 22.04, Debian 12)".

> You need a Mac with Apple silicon on macOS 15 or later, or a 64-bit Intel or AMD Linux machine, such as Ubuntu 22.04 or newer.
> You do not need Docker, and you do not need Solidity installed.
> On anything else, you can build from source; the link is in the description.

## 2. Download and run the installer

**Screen:** type:

```sh
curl -fsSLO https://github.com/KBryan/verified-solidity/releases/latest/download/install.sh
```

> We download the install script to a file, so you can read it before you run it. That is a good habit.
> On a Mac, do use curl for this, and not your browser: the compiler is not signed with an Apple certificate, and macOS blocks it if a browser downloaded it.

**Screen:** scroll through `less install.sh` for a few seconds, then type:

```sh
sh install.sh
```

> It never asks for your password.
> It downloads three things: the compiler, the theorem prover Z3, and the Solidity compiler.
> Each one is compared with a checksum before it is used.
> And it keeps its own copies of Z3 and solc, so if you have those already, yours do not change.

**Screen:** the output ends like this, with your home directory:

```
Installed reachc 0.1.16 (c4e3335ef917ccd197d71aae38faea912cd50a22) - Reach compiler, z3 4.12.5 and solc 0.8.26 in /Users/you/.local/share/reachc/0.1.16
Add this line to your shell's profile, such as ~/.profile or ~/.zshrc:
  export PATH="/Users/you/.local/bin:$PATH"
To verify a program: reach-sol index.verum
```

## 3. Put it on your PATH

**Screen:** highlight the `export` line, then type:

```sh
echo 'export PATH="$HOME/.local/bin:$PATH"' >> ~/.zshrc
```

On-screen note: "bash: use ~/.bashrc".

> If you see this line about your PATH, your terminal does not know where to find the compiler yet.
> On a Mac, this command adds it to your zsh settings. If you use bash, put it in your bashrc instead.
> If you did not see that line, skip this step.

**Screen:** open a new terminal window.

> Then open a new terminal, so that it takes effect.

## 4. Check it

**Screen:** type:

```sh
reachc --version
```

```
reachc 0.1.16 (c4e3335ef917ccd197d71aae38faea912cd50a22) - Reach compiler
```

> If you see a version number, you are done. Yours may be newer than mine.
> It says Reach because Verum is built on the Reach compiler.
> There are two commands. `reachc` is the compiler, and `reach-sol` runs it to produce verified Solidity. That second one is the one we will use.

**Screen:** end card.

> Next: your first program.

## For the description

- Build from source: `https://github.com/KBryan/verified-solidity/blob/main/docs/src/guide/verified-solidity-start/index.md`
- Releases: `https://github.com/KBryan/verified-solidity/releases`.
  Watch them: the compiler does not look for updates, and a release can fix a mistake in the verifier.
- To uninstall, delete `~/.local/share/reachc`, `~/.local/bin/reachc` and `~/.local/bin/reach-sol`.
