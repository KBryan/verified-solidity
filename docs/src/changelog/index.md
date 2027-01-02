# {#guide-changelog} Changelog

Below is a list of changes to Reach.
Versions and changes-within-versions are listed in reverse-chronological order: newest things first.
Entries dated 2026 and later are changes made in this independent continuation of Reach.

## Next release

These changes correct security mistakes in the JavaScript standard library, in the RPC server, in the commands that start it, and in its clients.
The Docker images and the packages of the original Reach still have them, and `{!cmd} reach` uses those images unless you build others.
They also correct two mistakes in the verifier, which accepted false claims: one about Algorand, and one about Ethereum.
And they correct one in the optimizer, which gave wrong contracts on every network: a loop or a `{!rsh} View` could use an old value of a `{!rsh} Map`.

+ 2027/01/02: **Security:** A loop or a `{!rsh} View` could use an old value of a `{!rsh} Map`, in the contract and in the proof.
  This happened in two cases:
  - A program read or wrote an entry of a `{!rsh} Map` before a `{!rsh} while` or a `{!rsh} parallelReduce`, and read the same entry in the loop or after it, with the same key, such as the address of a `{!rsh} Participant`.
    If the loop writes that `{!rsh} Map`, the read still gave the value from before the loop, every time.
  - A program read or wrote an entry before it set a `{!rsh} View`, and the function of the `{!rsh} View` reads the same entry.
    The `{!rsh} View` then always gave that value, also after a later step wrote another one.

  The verifier saw the same old value, so it accepted false claims, such as that the entry never changes, and refused some true ones.
  In one verified program, a participant could take out what they had put in again and again, until the money of the others was gone.
  Apart from that, the verifier checked the claims in the function of a `{!rsh} View` only with the `{!rsh} Map` as it was where the `{!rsh} View` was set, for example that `{!rsh} 10 - m[who]` does not wrap around.
  Versions up to 0.1.24 have these mistakes.
  Now the entry is read again, and the claims in a `{!rsh} View` are checked again at the end of each step that may have changed a `{!rsh} Map` that it reads.
  If you compiled a program that does either, in Reach or in Verum, compile it again and compare the Solidity or TEAL.
  Names with a number, such as `{!rsh} v12`, can change for no reason; if anything else did, then the deployed contract has the mistake.
  A read with another key, such as `{!rsh} m[this]` in an API call, was not affected.
+ 2027/01/02: The verifier took `start + n` not to overflow in `{!rsh} BytesDyn.slice(d, start, n)`, without a proof.
  So if a program allowed a `start` near `{!rsh} UInt.max`, and no other that is out of bounds, then the slice was accepted, and so was any claim after it, even `{!rsh} assert(false)`.
  The contract then read memory outside of `d`, and did not fail.
  Versions up to 0.1.24 have this mistake.
  Now the verifier proves that `n` is at most the length, and that `start` is at most the length minus `n`.
  If you compiled a program with `{!rsh} BytesDyn.slice`, compile it again, and read a failure as a possible bug in the deployed contract.
+ 2027/01/01: On Algorand, an error of the JavaScript standard library could have the private key of an account in it.
  This happened if `{!js} transfer`, `{!js} fundFromFaucet`, `{!js} launchToken`, or the `{!js} mint` or `{!js} optOut` of a token failed, and if a program passed an account where a number or bytes go.
  With `{!cmd} REACH_DEBUG`, the library also printed the key of an account that a program passed as an argument.
  Now it says `<secret>` instead of the key.
  If others can read such an error or such output, then move everything that the account has to a new account.
+ 2027/01/01: If `{!js} newAccountFromSecret` could not read a private key, for example because it did not start with `0x`, then the error repeated the key.
  Now it says only what is wrong.
+ 2027/01/01: On Ethereum, if a user gave no mnemonic phrase to the wallet of `{!js} walletFallback`, then they got a new account, and were not told.
  Its key was gone when the page closed, with all that the account had.
  Now `{!js} getDefaultAccount` fails.
+ 2027/01/01: The verifier accepted false claims about Algorand: a truncating cast `{!rsh} UInt(w, true)` was taken to keep its value, and so to show that `w` fits in a `{!rsh} UInt`.
  On Algorand it keeps the low 64 bits, so `{!rsh} UInt256(UInt(w, true)) == w` verified, and so did what follows from it, such as that `x * 2^64` does not overflow; both are false there.
  Versions up to 0.1.24 have this mistake.
  Now the verifier takes the result to be `w` modulo `{!rsh} UInt.max + 1`.
  On Ethereum a `{!rsh} UInt` is as wide as a `{!rsh} UInt256`, so the cast never changes a value, and nothing that was proved for Ethereum was false.
  If you compiled a program with a truncating cast for Algorand, compile it again, and read a failure as a possible bug in the deployed contract.
  If it is only for Ethereum, and needs `{!rsh} UInt256(UInt(w, true)) == w`, which is true there, then it no longer verifies either; `{!rsh} check(w <= UInt256(UInt.max))` shows it.
+ 2027/01/01: Anyone who could reach the port of the RPC server could stop it, without the API key, with one request over HTTP/2.
  The server now accepts only HTTP/1.1, which every client uses.
+ 2027/01/01: If a request failed, the RPC server repeated it in its answer, and the Go client printed that.
  So a private key or a mnemonic phrase could end up in a log.
  The answer now has only a message.
  With `{!cmd} REACH_DEBUG`, the server and its clients no longer print the arguments of `{!js} newAccountFromSecret`, `{!js} newAccountFromMnemonic` and `{!js} setProviderByEnv`, and the standard library no longer prints the environment or the tokens of an Algorand node.
+ 2027/01/01: On a live network, `{!cmd} reach rpc-server` and `{!cmd} reach rpc-run` no longer start with the development key or certificate, which are public.
  The `{!cmd} reach` script does not start the RPC server of the original Reach on a live network at all.
  See [`reach rpc-server`](##ref-usage-rpc-server).
+ 2027/01/01: `{!cmd} reach rpc-run` showed the API key to other users of the computer, in the arguments of `curl`, and printed it with `{!cmd} REACH_DEBUG`.
  It no longer does.
  If you set `{!cmd} REACH_RPC_TLS_REJECT_UNVERIFIED` to `1`, it now also checks the certificate of the server before it sends the key.
+ 2027/01/01: If the JavaScript RPC client was told not to verify the certificate of the server, no other connection of the program was verified either.
  Now that holds only for its own requests.

## 0.1.24: 2027/01

With this version, two kinds of programs that stopped the compiler with an internal error get an error that says what is wrong, and where.
It corrects nothing in the verifier, so you do not have to compile a program again.

+ 2027/01/01: The names `fixed`, `ufixed` and `Memory`, and `_F` or `array_set` with a number after it, cannot be the name of a function in a contract on Ethereum.
  They now give the error @{seclink("RETH0003")}, and no longer one that says that the compiler has a mistake.
+ 2027/01/01: On Ethereum, a program with a value of the type `{!rsh} Bytes(0)`, which Solidity does not have, gives the error @{seclink("RETH0001")}, which says where it is.
  Before, the compiler said that it had a mistake.

## 0.1.23: 2027/01

With this version, a contract written in Verum can have a function whose name a standard fixes, such as ERC-1271's `isValidSignature`.
It corrects nothing in the verifier, so you do not have to compile a program again.

+ 2027/01/01: A function of a Verum `api` or `view` can have an exact name in the contract's ABI, with `f as "name": T`.
  So a contract in Verum can have a function whose name a standard fixes, such as `isValidSignature` of ERC-1271.
  Its name with the `api` or `view` in front stays as well.
  In Reach, `{!rsh} View` takes such names as a fourth argument.
  See [the guide](##guide-verum-abi-names) and `examples/erc1271-verum`.
+ 2027/01/01: Two functions with the same name and arguments (@{seclink("RE0131")}) or the same selector (@{seclink("RETH0004")}), and a name that Solidity does not accept (@{seclink("RETH0003")}), give an error that says where they are.
  Most of these were reported as a mistake in the compiler before.

## 0.1.22: 2026/12

This version corrects two mistakes in the verifier, and the compiler has a new name: `reachc` is now `verumc`.

The verifier could say that an honest participant's step is never refused, when it can be.
Versions 0.1.14 to 0.1.21 have both mistakes, and earlier ones can have them too.

**The contracts that the compiler emits do not change, and they always checked each condition.**
So nobody gets past a condition because of this, and you do not have to replace a contract only because it was compiled with an earlier version.
But if your program needs such a step to pay money out, the money can wait for a step that is always refused.

You can be affected if your program has a `{!rsh} require`, a `check` in the `checking` part of a Verum program, or a claim in a participant's local code, and one of these is true:

+ It has a `{!rsh} ParticipantClass`.
+ It uses `{!rsh} didPublish`.

To find out, compile your program again with this version.
If it verifies, none of those claims rests on these mistakes.
That does not mean that the verifier has no others.
If it is refused, the message names the claim that nobody had proved.

+ 2026/12/31: `reachc` is now `verumc`, with the same options.
  `reach-sol FILE` is now `verumc --sol FILE`, also with the same options.
  Neither old name is installed any more.
  An installation of 0.1.21 or older is not changed, so its `reachc` stays that old version: delete `~/.local/bin/reachc`, `~/.local/bin/reach-sol` and `~/.local/share/reachc`.
  The new name is also in what a script can read: errors begin with `verumc:`, `--version` prints `verumc`, and `vr_compiler` in `verify.json`, and the same field in the other JSON files, has the name `verumc`.
  The archives of a release are called `verumc-VERSION-PLATFORM.tar.gz`.
  The contracts that the compiler emits, and what it proves, do not change.
  `reach sol` and `reach compile` stay as they are.
+ 2026/12/31: `--sol` lists the files that it wrote, which `reach-sol` did before.
+ 2026/12/30: The verifier took the private values of a `{!rsh} ParticipantClass` to be the same for all of its members.
  So a `{!rsh} require` that compares what two members publish could be proved, though an honest member can fail it.
  If a member checked that its value is not that of an earlier sender, every later `{!rsh} require` could be proved, even a false one.
  Now each publication of a class comes from a member with values of its own, and two are the same member only if they have the same address.
  Contracts do not change, and they always checked each `{!rsh} require`.
  Programs without a `{!rsh} ParticipantClass` are not affected by this.
+ 2026/12/31: The verifier took the answer of `{!rsh} didPublish` to be the same for everybody, though it is `{!rsh} true` only for the one who sent.
  So if one participant went on after `{!rsh} true` and another after `{!rsh} false`, every later `{!rsh} require` could be proved, even a false one.
  This needs no `{!rsh} ParticipantClass`.
  Now each participant, and each member of a class, has an answer of its own, and `{!rsh} true` says that it is the sender.
  Contracts do not change, and they always checked each `{!rsh} require`.

## 0.1.21: 2026/12

This version corrects a mistake in the verifier: it could say that an honest participant's step is never refused, when it can be.
Versions 0.1.14 to 0.1.20 have it, and earlier ones can have it too.

**The contracts that the compiler emits do not change, and they always checked each condition.**
So nobody gets past a condition because of this, and you do not have to replace a contract only because it was compiled with an earlier version.
But if your program needs such a step to pay money out, the money can wait for a step that is always refused.

You can be affected if both of these are true:

+ More than one participant can act in your program, or it has an API.
+ It has a `{!rsh} require`, a `check` in the `checking` part of a Verum program, or a claim in a participant's local code.

To find out, compile your program again with this version.
If it verifies, none of those claims rests on this mistake.
That does not mean that the verifier has no others.
If it is refused, the message names the claim that nobody had proved.

+ 2026/12/30: The verifier could prove, for free, that an honest participant's step is not refused.
  When it assumed that all participants are honest, it took what each of them checks before a publication to be true at once, though only one of them sends.
  So a `{!rsh} require`, or a claim in a participant's local code, could be proved from what somebody else checked, and any such claim was proved if two participants or API functions check opposite things.
  A claim in an API's local code, or a `{!rsh} require`, could also be proved from what an earlier caller had checked.
  Now what one participant, or one caller of an API, checked no longer counts for another.
  Claims in consensus steps other than `{!rsh} require`, such as `{!rsh} assert`, invariants and balances, were also proved with nobody honest, and are not affected.
  Contracts do not change, and they always checked each `{!rsh} require`.
  If your program is now refused, make the participant that publishes `{!rsh} assume` the condition as well.
+ 2026/12/30: The compiler warns, with @{seclink("RW0010")}, when a step can never succeed because its conditions contradict each other.
  Every claim after them was proved, but about nothing, and until now nothing said so.
  It does not change what is proved or emitted.
  `--diagnostics` reports it as `vacuous_proof`, and `verify.json` has two new fields, `vr_vacuous` and `vr_vacuousUndecided`.
+ 2026/12/30: Added a page on tests that are written in Verum (@{seclink("guide-verum-tests")}).
+ 2026/12/30: `reachc --test` also tests steps of participants after the first, with `publish`, and steps after a time limit, with `timeout`; see [its options](##ref-usage-compile).
+ 2026/12/30: `reachc --test` also runs tests on random values: a test with parameters is one; see [its options](##ref-usage-compile).
+ 2026/12/30: Compiling a `.test.verum` file as a program, or importing one, now fails with @{seclink("RP0016")}, which says to use `reachc --test`.
  Before, the error was about an unbound name.

## 0.1.20: 2026/12

This version corrects a mistake in the compiler for Ethereum: a contract that pays with a raw call could give the callee too little gas.
**Contracts that are already deployed keep the problem.**
Versions 0.1.14 to 0.1.19 have it.

You are affected if your program pays with `{!rsh} Contract.rawCall`, as in `{!rsh} Contract.rawCall(target).pay(amount)(data, gas)`, also in a `.rsh` file that a `.verum` program imports.
Other programs are not affected.
If yours is, compile it again with this version and replace the contract.
It matters most if the contract uses something up even when the call fails, such as a signature or an allowance.

+ 2026/12/29: **Security:** On Ethereum, a `{!rsh} Contract.rawCall` that pays could give the callee too little gas.
  Whoever sends the transaction could choose a gas limit for which the contract went on, but the callee got less, by about 60 gas on Osaka and 3,100 on Amsterdam, if the call paid a cold account that delegates to other code (EIP-7702).
  On Amsterdam, which costs more, a payment to any cold contract is affected too, by about 160 gas.
  The EVM adds 2,300 gas to a call that pays, so the callee still got what the program asked for, except on Amsterdam if the account delegates: there it could get about 800 less.
  The callee could then fail where it should have succeeded.
  In the other cases, only a callee that also relies on the 2,300 gas could fail.
  The contract now keeps 20,000 gas for the call itself, and not 14,500, so a transaction needs up to 5,500 more gas.
+ 2026/12/29: Added `reachc --test FILE.test.verum`, which runs tests that are written in Verum on the emitted contract, with Foundry; see [its options](##ref-usage-compile).

## 0.1.19: 2026/12

This version corrects three mistakes in the compiler for Algorand.
A program could verify, and the contract for Algorand could still do something else than what was verified.
**Contracts that are already deployed keep the problem.**
Versions 0.1.14 to 0.1.18 have all three, and earlier ones can have them too.

**If you use only the Solidity output, you are not affected.**

On Algorand, a program, `.rsh` or `.verum`, can be affected if it has one of these:

+ `{!rsh} x * y / k` with a constant `{!rsh} k`, where the next thing that is computed uses the same constant, such as `{!rsh} (x * y / 8) % 8`.
+ An `{!rsh} Array.map` or `{!rsh} Array.reduce` whose body uses a value from outside of the loop.
+ A `{!rsh} BytesDyn` or `{!rsh} StringDyn` that a caller gives, or that is stored or returned.

To check a deployed contract:

1. Compile its source again with the version that you deployed it with, and then with this one.
1. Compare the two `.appApproval.teal` files.
   If they are the same, these mistakes are no reason to replace the contract.
1. If they differ, the contract may give wrong results or refuse calls.
   Check what relies on the calculation or loop that changed, and assume that it is affected until you know.
   If the new file only refuses everything, the program needs the size of a `{!rsh} BytesDyn` or `{!rsh} StringDyn`: use `{!rsh} Bytes(n)` instead.

Between a version before 0.1.18 and this one, the files can also differ because of other changes.

The changes are:

+ 2026/12/29: **Security:** On Algorand, the optimizer removed a multiplication and a division if their result was used right before the constant that it was divided by, so `{!rsh} (x * y / 8) % 8` became `{!rsh} x % y`.
  A contract could give a wrong result that breaks what was proved about it, or refuse a call.
  Ethereum is not affected.
  **Contracts that are already deployed keep the problem**: compile them again, and see if the `.teal` file changes.
+ 2026/12/29: **Security:** On Algorand, `{!rsh} Array.map` and `{!rsh} Array.reduce` could read a wrong value after their first iteration.
  A value from outside of the loop could lose its place to a variable of the loop's body, in `.rsh` and `.verum` programs.
  The program still verified, but the contract could give wrong results, break what was proved, or refuse calls.
  Ethereum is not affected.
  **Contracts that are already deployed keep the problem**: compile again a program with such a loop, and compare the TEAL.
  If it changed, check whether the deployed contract relies on the result of the loop.
+ 2026/12/29: **Security:** On Algorand, a program that needs the size of a `{!rsh} BytesDyn` or `{!rsh} StringDyn` now gets a contract that refuses everything, also its own creation.
  Such a program was never supported, and there was only a warning.
  The contract that was emitted all the same used 32 bytes as the size, so it could cut a longer value without failing.
  The JavaScript standard library already refused to deploy it, but the `.teal` file could be deployed in another way.
  Ethereum is not affected.
  **Contracts that are already deployed keep the problem.**
+ 2026/12/29: `{!rsh} <<` and `{!rsh} >>` work on Algorand, on `{!rsh} UInt` and `{!rsh} UInt256`.
  Before, the compiler stopped with an internal error.
+ 2026/12/29: Added `{!js} stdlib.lsh`, `{!js} stdlib.rsh`, `{!js} stdlib.lsh256` and `{!js} stdlib.rsh256` to the JavaScript standard library.
  The compiler already used the first two for `{!rsh} <<` and `{!rsh} >>`, so a shift that the frontend computed failed with a `TypeError`.
  A program with shifts needs both this version of the compiler and this version of the library.

## 0.1.18: 2026/12

This version corrects a mistake in the verifier: it could accept a false claim that a secret is `{!rsh} unknowable`.
**Contracts that are already deployed keep the problem.**
Versions 0.1.14 to 0.1.17 have the mistake, and earlier ones can have it too.

It affects a program, `.rsh` or `.verum`, that uses `{!rsh} unknowable` about a value that it computes more than once.
Compile it again with this version:

+ If `{!rsh} unknowable` is now refused, read this as a leak: what the contract publishes can give the value away.
  Check whether the deployed contract relies on that secret.
+ If it still verifies, the contract does not have to be replaced because of this.

A program without `{!rsh} unknowable` is not affected.

The changes are:

+ 2026/12/28: **Security:** `unknowable` accepted a false claim about a value that the program computes twice, if the other copy was published, and now rejects it.
  This affects `.verum` and `.rsh` programs, such as one that publishes `{!rsh} _s % 10` and claims that another `{!rsh} _s % 10` is unknowable.
  Only claims with `unknowable` were wrong: what is proved about balances, arithmetic and assertions is not affected.
+ 2026/12/27: Added `scripts/verum-hunt.py`, an experiment that looks for bugs in a deployed contract by comparing it with a proved Verum program on a local fork, and a guide (@{seclink("guide-verum-hunt")}).
  It found 5 of 19 known mistakes in contracts that others chose, so finding nothing does not show that a contract is safe.

## 0.1.17: 2026/12

This version corrects two mistakes in the compiler.
**Contracts that are already deployed keep them.**

+ With verified arithmetic, an operation on two numbers of the program was not verified.
  This affects a program, `.rsh` or `.verum`, in which such an operation has no result as a `{!rsh} UInt`, such as `{!rsh} 3 - 7` inside a longer calculation.
  Compile it again with this version: if it is refused with `sub wraparound`, `add overflow` or `mul overflow` at such an operation, the deployed contract uses the result that integers without limits give, so check whether that is what you meant.
  If it still verifies, the contract does not have to be replaced because of this.
+ An array could be read or written in a branch that was not taken, and the contract then refused the call.
  This affects a program, `.rsh` or `.verum`, that reads or writes an array, at an index that is not constant, in a conditional expression or in an `{!rsh} if` that only computes a value.
  It can verify in both versions, so whether it verifies says nothing about the deployed contract.
  Look for calls whose index can be outside of the array, or compile again and replace the contract.

Before you change to this version:

+ A program with such an operation on two numbers is refused.
+ A program with arrays in its branches can have more theorems to prove than before.

The changes are:

+ 2026/12/27: The new field `vr_deploys` in `verify.json` names each app that this one deploys, with the companion contracts of that app that are not proven.
  Before, with `--companion-check=warn`, only the report of the deployed app showed them.
+ 2026/12/27: **Security:** where arithmetic is verified, as with `{!cmd} reach sol` and in Verum, arithmetic on two numbers of the program is verified too.
  Before, the compiler computed it on integers without limits and claimed nothing, so `{!rsh} (3 - 7) + 9` was accepted as `{!rsh} 5`, and `{!rsh} assert(3 - 7 < 0)` was proved.
  Such a program is now refused with `sub wraparound`, `add overflow` or `mul overflow`.
  A program without such an operation gives the same contract as before.
  A division of a number by `{!rsh} 0` stopped the compiler with an internal error.
  Now it is refused with `div by zero`, or, where arithmetic is not verified, fails when it is reached.
+ 2026/12/27: An array is read or written in a branch only when that branch is taken.
  Before, `{!rsh} i < 3 ? a[i] : 7` could read the array before it checked `{!rsh} i < 3`, in `.rsh` and `.verum` programs.
  With an index outside of the array, the contract then refused the call instead of using the other value.
  This affects Algorand, and Ethereum when the value that is read is used more than once, or is read in a function given to `{!rsh} map`.
  Nothing false was proved because of it, but a call that is refused can leave a contract stuck.
  Contracts that are already deployed keep the problem: compile again a program that reads or writes an array, at an index that is not constant, in a conditional expression or in an `{!rsh} if` that only computes a value.
+ 2026/12/27: The examples `api-call`, `nft-auction-api`, `simple-nft-auction` and `timeoutception` verify with `{!cmd} reach sol` again.
  They add to the time, which needs a bound since 0.1.16.
+ 2026/12/27: `--verum-only` refuses a program, with @{seclink("RP0015")}, unless it and everything it imports are `.verum` files.
  Verum's rules do not apply inside an imported `.rsh` or `.rmo` file.
  See @{seclink("guide-verum-only")}.

## 0.1.16: 2026/12

This version corrects a mistake in the verifier: it could prove false claims about time, and anything at all after a check that a number of blocks has passed.
**Contracts that are already deployed keep this problem.**
Compile again every program, `.rsh` or `.verum`, that uses:

+ `{!rsh} thisConsensusTime`, `{!rsh} lastConsensusTime`, `{!rsh} baseWaitTime` or `{!rsh} relativeTime`;
+ or `{!rsh} thisConsensusSecs`, `{!rsh} lastConsensusSecs`, `{!rsh} baseWaitSecs` or `{!rsh} relativeSecs`, about its first step.

If it no longer verifies, read the failure as a possible mistake in the deployed contract.
If it still verifies, the contract does not have to be replaced because of this.

Before you change to this version:

+ With verified arithmetic, as with `{!cmd} reach sol` and in Verum, adding to the time may need a bound that it did not need before, such as `{!rsh} enforce(thisConsensusTime() <= UInt.max - n)`.
  Without it, the failure is `add overflow`, or `sub wraparound` at a `{!rsh} relativeTime`.
  Put the bound in the step that the wait counts from.
  If a participant publishes `n`, put `{!rsh} enforce(n <= UInt.max)` before the bound.
+ A program that claims that the time increases between two steps is refused, because both can be in one block.
+ `{!cmd} reach sol` refuses a program with two different companion contracts of the same name, and one with a companion contract that changes during the compile.

The changes are:

+ 2026/12/27: **Security:** claims about time could be proved and be false, in `.rsh` and `.verum` programs.
  The verifier assumed that each step is exactly one block after the step before, and that the first is in block 0, at second 0.
  So anything could be proved after a check that a number of blocks has passed, also that only one account is paid.
  Now it assumes only that time does not go back.
  A program is affected if it uses `{!rsh} thisConsensusTime`, `{!rsh} lastConsensusTime`, `{!rsh} baseWaitTime` or `{!rsh} relativeTime`, or the seconds of its first step: compile it again.
  Contracts that are already deployed keep the problem.
  With verified arithmetic, adding to the time may need a bound that it did not need before, such as `{!rsh} enforce(thisConsensusTime() <= UInt.max - n)`.
+ 2026/12/26: The editor knows `muldiv`, `sqrt`, `pow`, `isNone`, `thisConsensusSecs`, `absoluteSecs`, `relativeTime` and `relativeSecs` in `.verum` files, and @{seclink("guide-verum-reference")} lists them.
+ 2026/12/26: A new Verum example, `examples/spending-limit-verum`: a treasury from which one account may spend, up to a limit in each period.
+ 2026/12/26: `{!cmd} reach sol` refuses a program with two different companion contracts of the same name, such as `a/Vault.sol:Vault` and `b/Vault.sol:Vault`.
  Before, one copy replaced the other in the output folder, and `verify.json` gave it as the source of both.
  The contract itself was compiled from the right files.
  This includes two with the same text that import different files.
+ 2026/12/26: A companion contract that changes while the compiler runs makes the compile fail.
  Before, the copy in the output folder could differ from what was compiled and analyzed, and `verify.json` said that the program was verified.
+ 2026/12/26: `verify.json` lists the companion contracts of each app.
  Before, those of an app that deploys another app were listed for the other one, and one that is named outside every app was listed only for the first.
+ 2026/12/26: Every compile removes the `verify.json` of an earlier compile of the same app.
  Before, without `--sol`, one that said `verified` could stay after a compile that failed.
  It also removes that of an app that this one deployed in the earlier compile, and with `--sol` the other files of both.
  The new field `vr_deployedBy` says which app that is.
+ 2026/12/26: Two new Verum examples: `examples/verum/14-pull-auction`, in which losing bidders collect their own money, and `examples/sale-verum`, with a `fork` and a library.
  @{seclink("guide-verified-solidity-examples")} lists the Verum examples by what you want to write.
+ 2026/12/26: `examples/verified-bank`, `examples/verified-crowdfund` and `examples/verum/11-village-granary` prove what their maps add up to, or how many entries they have, instead of checking a part of it when they run.

## 0.1.15: 2026/12

This version corrects contracts that did not do what was proved, when somebody sent or returned bytes that the frontend never makes, or when the product in a `{!rsh} muldiv` was too large.
**Contracts that are already deployed keep these problems.**
Compile and deploy again:

+ on Ethereum, a program that hashes a value with a `{!rsh} Data` or a `{!rsh} Null` in it, such as a `{!rsh} Maybe`, compares it with `{!rsh} ==`, or uses it as the key of a `{!rsh} Map`;
+ on Algorand, a program that does the same with a `{!rsh} Data`, that takes arguments, or that calls other contracts;
+ on Ethereum, a program that uses `{!rsh} muldiv` and verifies arithmetic, as `{!cmd} reach sol` and Verum always do, or that uses `{!rsh} veriMuldiv`;
+ on either, a program that uses `{!rsh} verifyMuldiv` in a consensus step, or whose loop invariant calls something with an `{!rsh} enforce` or a `{!rsh} require` in it.

Each is described below, under **Security**.

Before you change to this version:

+ On Algorand, contracts can get larger, and their transactions can have higher fees.
  Another program that calls such a contract without the frontend must send arguments that are encoded exactly as their types.
+ `{!cmd} reach sol` refuses a contract that is too large for Ethereum, which it accepted before.
+ On Ethereum, a program that uses `{!rsh} muldiv` may need a bound that it did not need before.
+ An `{!rsh} enforce`, `{!rsh} require` or `{!rsh} verifyMuldiv` in a loop invariant is proved, so a program with one may be refused.
  If the claim is about a loop variable, state its bound first, as in `{!rsh} i <= 3 && f(i)`.
  A claim about the values of a `{!rsh} Map`, in the function of `{!rsh} Map.all` or `{!rsh} Map.reduce`, may not be provable even if it is true.

The changes are:

+ 2026/12/26: `{!cmd} reachc --reproduce REPORT` verifies a program again from its `verify.json`, without the cache, and says whether the result is the same.
  See @{seclink("guide-verified-solidity-reproduce")}.
+ 2026/12/26: The compiler no longer leaves a `.solc.json` file next to a companion contract, so it can be in a folder that is read-only.
+ 2026/12/26: The example of a `{!rsh} Contract.evmRead` can use the time, or the number and hash of the block before, of the block in which the contract is deployed.
  A contract that reads beacon roots or block hashes can then be deployed on any day, and not only until the system contract forgets the block in its example.
  See @{seclink("evm-read-deploy")}.
+ 2026/12/26: **Security:** a false `{!rsh} enforce`, `{!rsh} require` or `{!rsh} verifyMuldiv` in a loop invariant is refused, in `.rsh` and `.verum` programs.
  The verifier assumed that the contract checks it, but the contract does not have the invariant.
  Anything could be proved from it, about the loop and what follows.
  Now these claims are proved with the invariant, wherever the loop is entered or continued.
  Contracts that are already deployed keep the problem.
+ 2026/12/26: **Security:** on Ethereum, a claim about `{!rsh} muldiv` or `{!rsh} veriMuldiv` could be proved and be false.
  In `{!rsh} muldiv(a, b, c)` the contract computes `a * b` modulo 2^256, and the verifier computed it exactly.
  Nothing claimed that it fits, so a bank that sold shares for `{!rsh} muldiv(shares, 2, 2)` verified, and gave away 2^255 of them, with which the money of others could be withdrawn.
  Now the compiler claims that the product fits, and the program is refused with `mul overflow` if it may not.
  A bound such as `{!rsh} check(b == 0 || a <= UInt.max / b)` proves it.
  Programs only for Algorand, which has a wide product, are not affected, and neither is `{!rsh} safeMuldiv`.
  An `{!rsh} export` of a module has no `connectors` option, so there the product must fit also for a program only for Algorand.
  Contracts that are already deployed keep the problem.
+ 2026/12/26: **Security:** `{!rsh} verifyMuldiv` in a consensus step is checked by the contract, on Ethereum and on Algorand.
  Before, the verifier assumed that it held when participants are dishonest, and the contract did not check it, so whoever did not use the frontend could make it false.
  On Ethereum it now also claims that the product fits, and not only the quotient.
  Contracts that are already deployed keep the problem.
+ 2026/12/26: **Security:** on Algorand, a contract makes sure that what a remote call returns is a value of its type.
  Before, the contract that it called could return a `{!rsh} Bool` that acted as `{!rsh} true` but was not equal to it, or a `{!rsh} Data` of a variant that does not exist.
  Now any `{!rsh} Bool` that is not 0 is `{!rsh} true`, also the `0x80` of Algorand's ABI, and the call fails if there is no such variant or if there are too few bytes.
  Bytes to spare are still ignored.
  The checks add to the size and cost of programs with remote calls that return such types.
  Contracts that are already deployed keep the problem.
+ 2026/12/25: `verify.json` lists every claim, also those that were proven, with what settled each, in the new field `vr_obligations`.
  `vr_queries` has a digest of everything that the solver was asked, and `vr_networkAssumptions` lists payments of the network token, which are assumed not to overflow the balance.
  What is proven does not change.
  See @{seclink("guide-verified-solidity")}.
+ 2026/12/25: **Security:** on Ethereum, equal values of a `{!rsh} Data` type, such as a `{!rsh} Maybe`, could have different digests in a contract.
  Whoever called the contract could cause it, with something in the fields of variants that are not in use.
  `{!rsh} ==` could then be false for equal values, `{!rsh} !=` true, and a `{!rsh} Map` with such a key could miss an entry, although the verifier takes equal values to be equal.
  A `{!rsh} Null` argument had the same problem, also as the key of a `{!rsh} Map`.
  Generated contracts now clear those fields before they hash, which costs some gas, and make the same digests as the frontend.
  Programs that do not hash, compare or use as a key a value with a `{!rsh} Data` or a `{!rsh} Null` in it do not change.
  Contracts that are already deployed keep the problem.
+ 2026/12/25: `verify.json` has a published JSON Schema, `verify.schema.json`, which describes every field.
  See @{seclink("guide-verified-solidity")}.
+ 2026/12/25: `{!rsh} new Contract(code)` works without options, as documented.
  Before, it was an internal compiler error unless you passed `{!rsh} {}`.
+ 2026/12/25: **Security:** on Algorand, equal values of a `{!rsh} Data` type, such as a `{!rsh} Maybe`, could have different digests in a contract.
  Whoever called the contract could cause it, with something in the padding of the value.
  `{!rsh} ==` could then be false for equal values, `{!rsh} !=` true, and a `{!rsh} Map` with such a key could miss an entry, although the verifier takes equal values to be equal.
  Generated contracts now clear the padding before they hash the value or use it as a key, which adds to their size and cost, and make the same digests as the frontend.
  Contracts that are already deployed keep the problem.
+ 2026/12/25: A companion contract can be compiled for a later EVM than the program: `{!rsh} ContractCode({ ETH: { sol: 'V.sol:V', evmVersion: 'cancun' } })`.
  See @{seclink("guide-verified-solidity-interop-evm")}.
  solc's SMTChecker now analyzes each companion for the EVM that it is compiled for, which `smr_evmVersion` in `verify.json` records.
+ 2026/12/25: On Algorand, the compiler counts the cost of a subroutine in a loop for each time around, and not only once.
  Before, a contract could get too little budget, for example when it adds `{!rsh} UInt256`s in a loop, and then refused every call to that API, without a warning when it was compiled.
  Such programs now get more budget, so their transactions have higher fees.
+ 2026/12/25: `--algo-strict` makes the compiler fail, with @{seclink("RA0003")}, if a program certainly will not work on Algorand, for example because an API's arguments are over the limit.
  Without it, that is still only a warning.
+ 2026/12/25: **Security:** on Algorand, a contract refuses arguments that do not encode a value of their type.
  Before, whoever called it directly could send a `{!rsh} Bool` that acted as `{!rsh} true` but was not equal to it, or an argument that was too long, whose end became the start of the next one.
  The frontend never sends these.
  Another program that calls a contract must now send a `{!rsh} UInt` as 8 bytes, where fewer were accepted.
  The checks add to the size and cost of every contract with arguments.
  Contracts that are already deployed keep the problem.
+ 2026/12/25: `{!cmd} reach sol` refuses a contract that is too large to deploy on Ethereum, with @{seclink("RETH0002")}.
  Before, it succeeded, with a warning that the program "succeeds without optimization".
  `--allow-oversized` accepts such a contract, for a network that allows it.
  `{!cmd} reach compile` still accepts it, and its warning, @{seclink("RW0009")}, now says what is wrong.
+ 2026/12/25: The warning that Solidity "succeeds without optimization" is given only if it does.
  When every attempt fails, the error is the only message, and if the attempts fail for different reasons, it gives each.
  An error such as "stack too deep" is shown, where it was hidden by one about invalid JSON.
+ 2026/12/25: `{!rsh} Map.size` and `{!rsh} Map.count` can be used in invariants under `{!cmd} reach sol` and in Verum.
  Before, they always failed with `add overflow`, so a program could not say that each operation writes one new entry.
  `{!rsh} Map.sum` still fails.
  See @{seclink("vsp-map-invariants")}.
+ 2026/12/25: Errors, warnings and verification failures link to this repository's documentation, and no longer to that of the original Reach, which does not describe newer errors.
+ 2026/12/25: `verify.json` says what it is about: the digests of every file that the program was compiled from and of every file that was emitted, the options, and the version and settings of solc.
  The new fields are `vr_schemaVersion`, `vr_inputs`, `vr_options`, `vr_solc` and `vr_outputs`.
  Nothing that was there changes, and neither do generated contracts.
  See @{seclink("guide-verified-solidity")}.
+ 2026/12/25: The compiler stops if a file has changed when it is used a second time in one run.
+ 2026/12/25: Added `{!rsh} Contract.evmRead`, for Ethereum-like connectors, which reads from a precompile or system contract, such as the P-256 signature check, that the pinned solc need not know.
  The call cannot change anything, and the verification engine assumes nothing about the answer.
  The constructor runs an example, so the contract cannot be deployed where there is nothing to read.
  Programs that do not use it give the same contracts as before.
  With `{!rsh} code` in place of an address, it runs EVM code that the program brings, for opcodes that solc does not have, such as `CLZ`.
  The compiler refuses code that a stranger could remove or change.

## 0.1.14: 2026/12

This is the first version that this independent continuation of Reach releases, and it has everything since 0.1.13.
**If you verified a program with a version built before 2026/12/25, verify it again**: two mistakes in the verifier, below, could prove false claims.

+ 2026/12/25: There are releases, for Linux and for macOS on Apple silicon, so trying Verum no longer starts with building the compiler.
  An installer also downloads the z3 and solc that the compiler is tested with, and compares every file with a checksum.
  See @{seclink("guide-verified-solidity-start")}.
+ 2026/12/25: `{!cmd} reach` still uses the Docker images of Reach 0.1.13, because there are none for later versions.
+ 2026/12/25: `verify.json` says which compiler made it, in the new field `vr_compiler`, and `--diagnostics` gives the commit as well as the version.
  See @{seclink("guide-verified-solidity")}.
+ 2026/12/25: The compiler looks for z3 and solc before it proves anything, and says what to install if one is missing.
  It used to stop with `createProcess: does not exist`, for solc only after all the proofs.
  It warns with @{seclink("RW0008")} if one is not the version that it is tested with.
+ 2026/12/25: `{!cmd} reach sol` also writes `<src>.<app>.errors.json`, which gives the message and the line of your program for each number that the contract can put in a `ReachError`.
  Generated contracts do not change.
  See [the table of errors](##guide-verified-solidity-errors).
+ 2026/12/25: Programs with many nested conditionals verify faster again.
  The correction to calculations in branches, below, had made one of the examples take 45 minutes instead of 4.
  The same false claims are still refused, and no emitted contract changes.
+ 2026/12/25: **Security:** the verifier could prove a false claim about two different strings or byte strings that are written in a program.
  It told them apart by a 32-bit checksum, so it took `{!rsh} 'plumless'` and `{!rsh} 'buckeroo'` to be equal, as they have the same one.
  It now uses all of their bytes.
  Emitted contracts do not change, but a proof made by an earlier version should be made again, if the program has strings that somebody else chose.
+ 2026/12/25: **Security:** text in a program could become code in what the compiler makes from it, while the program was still reported as verified.
  The message of a `check` could do this in Solidity and in TEAL, a `StringDyn` in Solidity, and the name of a field, variant, view or remote function in the solver's queries, Solidity and JavaScript.
  Messages and strings are now escaped, and such names are refused, with @{seclink("RE0145")}.
  Generated contracts do not change otherwise.
  Whoever writes a program can do this, not whoever calls the contract: if you compiled a program that you did not write, look in it for `*/`, `Bytes.fromHex` in a message, and names in quotes.
+ 2026/12/25: `{!cmd} reach run` runs Verum programs, with the compiler built from this repository.
  It also accepts a program's file name, such as `index.verum`.
  A directory with both an `index.rsh` and an `index.verum` now needs one: `{!cmd} reach run` used to take `index.rsh`.
  See @{seclink("ref-usage-run")}.
+ 2026/12/25: CI now checks what Verum does with the vulnerable contracts from SmartBugs Curated, and runs the attacks on the emitted Solidity.
+ 2026/12/25: Added a prototype of a reference interpreter for a part of Verum, for testing the compiler.
  `scripts/check-verum-interpreter.sh` makes random calls on it and on the emitted Solidity, and compares them.
  It is not part of `reachc`, and no emitted contract changes.
+ 2026/12/25: Added a vault for an ERC-20 token to the Verum playground, in `examples/verum/13-token-vault`, whose accounts are proved to add up to what it holds.
  The compiler did not change for this: @{seclink("vsp-map-invariants")} shows how to prove a sum over a `{!rsh} Map`, which the guides said was impossible.
+ 2026/12/25: **The verifier could prove false claims.**
  **Compile again every program whose proofs you rely on, and review its deployed contract if it no longer verifies.**
  There were two mistakes, and both could hide a theft or money that is left behind:
  - A calculation in a branch was taken to be in range on every path.
    So `{!rsh} const d = x >= y ? x - y : 0;` proved `{!rsh} x >= y`, which is false whenever `x < y`.
    This affects `+`, `-`, `*`, `{!rsh} muldiv` and casts to a narrower integer in `? :`, in `&&` and `||`, and in an `if` or `match` that only computes a value, in `.rsh` and `.verum` programs.
  - `{!rsh} Map.reduce` and `{!rsh} Map.reduceWithKey` were taken not to depend on the order of the entries.
    The reference asks for this, but nothing checked it.
    The verifier now has to prove it, or it refuses the program.
    `{!rsh} Map.sum`, `{!rsh} Map.size`, `{!rsh} Map.all`, `{!rsh} Map.any` and their like never depend on it.

  A correct program can fail too, if its proof relied on the first mistake.
  Usually it needs a check on a published value, such as `{!rsh} check(x <= UInt.max)`.
  The emitted code changes slightly for some programs, because such a calculation now stays in its branch.
  See @{seclink("guide-verum-guarantees-fixed")}.
+ 2026/12/25: The compiler warns, with `RW0007`, when money can get stuck in a program: when it can hold money and no step pays it out, or none can without one named account.
  It is a warning and not a proof, and it changes neither what is proved nor what is emitted.
  `--diagnostics` reports it as `stuck_funds`, with the new `status` `possible`, and `verify.json` has a new field `vr_stuckFunds`.
  See @{seclink("guide-verum-guarantees-stuck")}.
+ 2026/12/24: On Ethereum, the getter that is generated for each `Map` (`_reachm_0Ref` and so on) is now refused while the contract pays ether, moves a token or creates a contract, as a `{!rsh} View` is.
  Before, it could show another contract the state from before the step.
+ 2026/12/24: On Ethereum, a contract can now pay ether to smart-contract wallets that need more than 2,300 gas to take it.
  Every contract that pays ether now holds a lock for the whole of each step, so the recipient cannot call it back, or read its `{!rsh} View`s, while it is paid.
  A step costs about 3,200 gas more, unless the contract held the lock already.
  A payment that is refused still reverts the step, now with a `ReachError` and not with the recipient's own message.
  A contract that uses `{!rsh} getUntrackedFunds()` no longer accepts ether during a step, except from a remote call that may send it back.
  Contracts that are already deployed do not change.
  See @{seclink("vsp-payouts")}.
+ 2026/12/24: On Ethereum, a contract now holds a lock for the whole of each step if its program uses tokens, `{!rsh} remote` or `{!rsh} new Contract`.
  Before, it did so only during remote calls.
  A token that calls its sender or recipient, as ERC-777 does, or the constructor of a new contract, could call back into the contract before its state was saved, and be paid more often than the program was proved to allow.
  Review any deployed contract that accepts such a token, or lets users choose one: contracts that are already deployed do not change.
  `{!rsh} View`s revert while a token transfer or a constructor runs; they can still be read during a remote call.
  A program that relies on being called back during a token transfer or by a constructor no longer works.
  Tokens that return nothing, such as USDT, now work.
  Tokens that take a fee on transfer or that rebase are still not supported.
  See @{seclink("vsp-tokens")}.
+ 2026/12/24: Every `api` in a Verum program must say who may call it: `api Owner by Merchant { ... }`, `api Shop by anyone { ... }`, or `api Buyer by rule { ... }` with `allowing this == buyer` on each function.
  The contract enforces the rule, and the verifier proves that it does.
  A program without `by` no longer compiles; review any deployed contract whose source does not check `this`.
  `allowing` can no longer be a name.
  See @{seclink("guide-verum-allowing")}.
+ 2026/12/24: On Ethereum, every contract now refuses ether that is sent without calling a function, and any call to a function that it does not have.
  Before, it accepted both, even after the program had ended, and the ether could never leave.
  It still accepts ether without data during a remote call that may send it back, and until the program ends if it uses `{!rsh} getUntrackedFunds()`.
  The bytecode of every contract changes, and its ABI no longer has a `fallback` entry.
  A remote contract that sends ether back **with data** is now refused, and so is a callback, such as a token's `onTokenTransfer`, that the program does not declare as an `{!rsh} API`.
  Contracts that are already deployed do not change.
  See @{seclink("guide-verified-solidity-programming")}.
+ 2026/12/24: `verify.json` records the solver that ran (`vr_solver`) and how many of its answers came from the cache (`vr_cache`).
  `--no-smt-cache` verifies without the cache.
  See @{seclink("guide-verified-solidity")}.
+ 2026/12/24: Corrected @{seclink("guide-verified-solidity-programming")}, which still described the `{!rsh} Map` invariant bug fixed on 2026/12/19 as open.
  A loop invariant about every entry of a `{!rsh} Map` may mention loop variables, and is proved again after each iteration.
+ 2026/12/24: Verum refuses a spread that replaces a field written before it, or could: `{ a: 7, ..r }` in a record, and `{ w: Bool, ..I }` where the interface `I` has a `w` or is imported.
  Write the spread first, and the field written by name counts.
  See @{seclink("guide-verum")}.
+ 2026/12/24: Verum refuses `array` and `Map.new` under another name, as in `let arr = array`, where it did not notice a refinement type that would not be proved.
  It accepts a name as the length in `Bytes(N)` and `Array(T, N)` where it refused one as a possible refinement: in `array`, `Map.new`, and the fields of interfaces.
  See @{seclink("guide-verum")}.
+ 2026/12/24: Verum refuses three things that it used to accept while losing part of what was written: a name written twice in a pattern, record or list of fields; a backslash in a string, which Reach would keep as a character; and a refinement type in `array` or `Map.new`, which was not proved.
  A program that uses one must be changed; review any deployed contract whose source does.
  See @{seclink("guide-verum")}.
+ 2026/12/24: On Algorand, a publication now fails if the transaction just before the payments that it expects also pays the contract, or if one of those payments closes the sender's account to the contract.
  Before, such funds were accepted, and by default went to the deployer when the application ended.
  Every program compiled for Algorand grows by about 75 bytes, or more if it uses several kinds of payment.
  Contracts that are already deployed do not change.
+ 2026/12/24: The VS Code extension and the Verum language server show inlay hints in Verum programs: the types of names, and the parameters that literal arguments are for.
  See @{seclink("guide-verum")}.
+ 2026/12/24: The VS Code extension and the Verum language server offer code actions in Verum programs: fixes for JavaScript spellings and other mistakes with one correction, and a `match`'s missing arms.
  See @{seclink("guide-verum")}.
+ 2026/12/24: The VS Code extension and the Verum language server format Verum programs: their indentation, spacing and blank lines.
  See @{seclink("guide-verum")}.
+ 2026/12/24: The VS Code extension and the Verum language server fold a Verum program by its structure: blocks, steps with their clauses, types, imports, comments and `// #region` sections.
  See @{seclink("guide-verum")}.
+ 2026/12/24: The VS Code extension and the Verum language server color the names in a Verum program by what they are, and contextual words such as `within` as keywords only where they are.
  See @{seclink("guide-verum")}.
+ 2026/12/24: The VS Code extension and the Verum language server show the parameters of a call as you write its arguments in a Verum program.
  See @{seclink("guide-verum")}.
+ 2026/12/24: The VS Code extension and the Verum language server give an outline of a Verum program: its declarations, and the steps of its protocol.
  See @{seclink("guide-verum")}.
+ 2026/12/23: The VS Code extension and the Verum language server rename a name in Verum programs, across the `.verum` files in the open folders, and refuse when the new name would collide with another.
  Completion also offers the cases of a `reduce` whose invariant has a message, and no longer offers a name bound in one `on` case in the others.
  See @{seclink("guide-verum")}.
+ 2026/12/23: **Security:** `unknowable` accepted some false claims, in Verum and in Reach programs, and now rejects them.
  A secret published through `fromSome`, `isSome` or similar was said to be unknowable, and so was a value that anyone can compute from public ones, such as one taken from the time of the block.
  Generated contracts do not change.
  If a program that uses `unknowable` is now rejected, the claim was false: check whether a deployed contract relies on it.
+ 2026/12/23: Tried Verum on a sample of 19 vulnerable contracts from SmartBugs Curated, in `research/verum/evidence/smartbugs`: it stops 10 of the mistakes, stops 3 more if the rule is stated, and accepts 5.
+ 2026/12/23: Compared Verum with Solidity's own tools on the thirteen mistakes in `examples/verum`, in `research/verum/evidence/solidity-tools`.
  Without a written property, solc, Slither and SMTChecker report five of them; with the right property, twelve.
+ 2026/12/23: The VS Code extension's language ID for Verum is now `reach-verum`, and its grammar's scope is `source.reach-verum`, so that it does not conflict with the extension of an unrelated language that is also named Verum.
  The language is still shown as "Verum", and `.verum` files need no change.
  If your settings name the old ID, as in `"[verum]"` or `files.associations`, change it to `reach-verum`.
+ 2026/12/23: The VS Code extension and the Verum language server find the references to a name in Verum programs, across the `.verum` files in the open folders.
  See @{seclink("guide-verum")}.
+ 2026/12/23: The VS Code extension and the Verum language server go to the definition of a name in a Verum program, including into imported `.verum` and `.rsh` files.
  See @{seclink("guide-verum")}.
+ 2026/12/23: The VS Code extension and the Verum language server show documentation when you hover over a word in a Verum program: what a keyword or built-in does, or the declaration of a name.
  Completion also offers an API call's arguments in its clauses, such as `paying`, and the names bound by a tuple pattern.
  See @{seclink("guide-verum")}.
+ 2026/12/23: `{!cmd} reach update` is disabled when `{!cmd} reach` runs in the published Docker image, because it replaced the `{!cmd} reach` script with upstream's, telemetry included.
  So are the other commands that could do so: `{!cmd} reach info --interactive`, `{!cmd} reach update-ide --script`, and `{!cmd} reach version-compare` unless it is given `--json` or `--non-interactive`.
  See @{seclink("ref-usage-update")} for how to update instead.
+ 2026/12/23: The VS Code extension no longer replaces your `reach` script when it updates Reach.
  The update ran in the published `reach-cli` image, which installed the upstream script, telemetry included; it now updates Docker images only, and the command that downloads the script fetches this fork's.
+ 2026/12/23: The VS Code extension no longer discards the settings in a folder's `.vscode/settings.json` when the file contains comments, and it keeps settings you already have.
+ 2026/12/23: The VS Code extension no longer fails to start when a file is open without a folder, which left Verum files with highlighting but no completion.
+ 2026/12/23: The Verum language server no longer writes debug output to standard output, which broke clients that start it with `--stdio`.
  It now runs in JetBrains IDEs through LSP4IJ, from a server template in `vsce/lsp4ij/verum` that you import; see @{seclink("guide-install-JetBrains-verum")}.
+ 2026/12/23: The VS Code extension completes Verum code: keywords and snippets for where the cursor is, names in scope, types, participants, `interact.` fields, API, view and event members, and the members of imported modules.
  See @{seclink("guide-verum")}.
+ 2026/12/22: Added a page on JavaScript frontends for Verum programs (@{seclink("guide-verum-frontend")}), with frontends for `examples/rps-5-loop-verum` and `examples/verum/07-merchant-shop`.
+ 2026/12/22: `vr_assumptions` in `verify.json` lists every payment of a non-network token, with `ba_kind` `tokenPayment`, because the verifier assumes that it does not overflow the contract's balance of that token.
  A pipeline that requires the list to be empty now fails for programs that accept tokens; review the entries instead.
+ 2026/12/22: Corrected four programs in `examples/verum`: a potion with no doses gives no points (level 04), the reveal deadline must be after the first one (05 and 06), and rations are shared among the members who have not taken theirs (11).
+ 2026/12/22: Recorded how reliably an AI agent repairs rejected Verum programs, in `research/verum/evidence/agent-repair`: 32 of 39 answers passed, and none weakened a guarantee.
+ 2026/12/22: In Verum, a keyword after `.` is a member name, so `xs.reduce(z, f)` and `Array.reduce` can be written.
+ 2026/12/22: In `examples/verum/10-multisig-treasury`, `approve` takes the number, payee and amount of the proposal, so a proposer can no longer replace or repeat a payment while an approval is on its way.
+ 2026/12/22: Evaluated the Verum programs in `examples/verum`: they are compared with contracts written by hand, every guard is removed in turn to see what notices, and who may call each function and whether money can leave are tested.
  @{seclink("guide-verum-guarantees")} now says how stray ether and large payments are treated.
+ 2026/12/22: Added `scripts/verum-testnet.sh`, which verifies a Verum program, deploys it to Base Sepolia, and can publish its source on Basescan.
  See `examples/verum/README.md`.
+ 2026/12/22: `{!cmd} reachc --diagnostics FILE` writes the result of compiling and every error as JSON, with the obligation and counterexample of a failed proof in the program's own names.
  It tells a refuted claim from one the solver could not decide, and both from a broken installation.
  See @{seclink("guide-diagnostics")}.
+ 2026/12/22: Verum programs can no longer be compiled with verification disabled.
  The environment variable that disables verification made `{!cmd} reachc` emit unverified Solidity for them.
+ 2026/12/22: Added a page on what Verum does and does not guarantee (@{seclink("guide-verum-guarantees")}), a guide for AI agents (@{seclink("guide-verum-agents")}), and twelve small Verum programs with rejected variants in `examples/verum`.
+ 2026/12/22: Added a Verum tutorial, which builds rock, paper, scissors in five verified steps (@{seclink("tut-verum")}), and a Verum reference (@{seclink("guide-verum-reference")}).
  The docs highlight Verum code with the VS Code extension's grammar.
+ 2026/12/22: Verum is the recommended language for new contracts.
  The getting-started guide builds its first contract in Verum, with the Reach version kept for comparison, and the guide index links the Verum guide.
+ 2026/12/21: Added Verum (`.verum`), a simple, functional contract language that lowers onto Reach and its verifier.
  Arithmetic verification is always on, type annotations are checked, refinement types are proved at every call and return, and `init`, `commit` and `exit` are inserted from the protocol's structure.
  Constructs that would lower to something less safe are refused with the new error RP0014.
  See @{seclink("guide-verum")}.
  `reduce` supports participant cases (`on P publishes x when e { ... }`) and a time limit (`within t else P publishes ()`).
  A timeout handler can be a block of steps (`within t else { ... }`), after which the program ends.
  `match` supports nested patterns, tuple patterns, literal patterns and guards.
  `==` and `!=` require both sides to have the same type.
  `fork { ... }` races its cases once, as Reach's `fork`; a case can continue with `then { ... }` and end the program.
  Protocols can declare views and events.
  The VS Code extension highlights `.verum` files and marks syntax errors as you type, with a parser generated from Verum's grammar.
  The compiler and the grammar agree, which refuses some programs that compiled before: names are ASCII; only spaces and tabs separate tokens; a protocol's declarations are separated by newlines or `;`; `_` is not a name (it may still ignore a parameter); the version after `verum` is numbers separated by dots; comments and strings may not contain a carriage return without a newline, U+2028, U+2029 or a bidirectional control; and `at`, `each` and `delete` take a name or list followed by members, calls and indexes.

+ 2026/12/20: Fixed compiling for Algorand with recent versions of `goal`, such as 5.1.2, which failed with `key "mapping" not found`.
  They write source maps with only the standard `mappings` key, and Reach read only the older `mapping` key.

+ 2026/12/19: Added a programming guide for verified Solidity, with three new examples: an escrow with a deadline, a bank with an account per depositor, and a fee splitter.
  See @{seclink("guide-verified-solidity-programming")}.

+ 2026/12/19: Fixed a soundness bug in verification: a loop invariant that reduces a `{!rsh} Map` with a function that mentions a loop variable, like `{!rsh} m.all((v) => v <= cap)`, could verify when it was false.
  If an iteration changed the variable but not the map, the verifier assumed that the result of the reduction had not changed.
  Programs with such invariants should be compiled again.
  One that is true can now fail to verify if the verifier cannot show that the change preserves it.

+ 2026/12/17: Added the `pq-authority-account` example, a port from Solidity of an ERC-1271 smart account whose authority is held by post-quantum LMS keys (RFC 8554).
  It accepts the same keys, EIP-712 messages and signatures as the original, and its LMS verifier is a contract of its own, so that each contract fits under the EIP-170 limit.

+ 2026/12/17: Comparing two `{!rsh} Bytes(n)` of at most 32 bytes with `{!rsh} ==` now compares their bytes, rather than their digests.
  It costs one comparison instead of two hashes, on every connector.

+ 2026/12/17: Reach now checks a Solidity contract's runtime code against the EIP-170 limit of 24576 bytes, and its creation code against the EIP-3860 limit of 49152.
  It used to hold the creation code, which also holds the constructor, to the runtime limit, so it rejected contracts that fit.

+ 2026/12/17: A `{!rsh} Contract.rawCall` whose amount the contract cannot pay now fails, as the EVM's `CALL` does, rather than being rejected by the verification engine.
  Its `{!rsh} ok` is `{!rsh} false`, and nothing is paid.

+ 2026/12/17: Solidity contracts are smaller.
  A function's memory variables are now allocated as one zeroed block, and a struct or array gets its memory object only where it is first written, instead of every nested object being allocated and zeroed on entry.

+ 2026/12/17: An `{!rsh} if` or `{!rsh} switch` in a consensus step whose branches only write to maps and emit events no longer copies the code after it into every branch.
  Such branches in a row, as in an unrolled loop over a map, used to grow the program exponentially: ten of them took minutes to verify, and the Algorand program grew too large to assemble.
  The verifier now applies a map write only on its branch's path, and the optimizer no longer reuses a map read from before such a branch.

+ 2026/12/17: Fixed the Solidity backend reusing one memory object across loop iterations.
  A loop body that built a tuple, object, struct, array or data value and stored it, for example in the array that `{!rsh} Array.map` returns, left every stored entry equal to the last one.
  The contract was wrong even though the program verified.

+ 2026/12/16: Added `{!rsh} sha256`, which computes the SHA-256 hash of a `{!rsh} Bytes(n)` or `{!rsh} BytesDyn` on every connector.
  Unlike `{!rsh} digest`, it hashes exactly the given bytes, so it can check hashes computed outside of Reach.
  Programs that define their own `{!rsh} sha256` must rename it.

+ 2026/12/16: Added `{!rsh} keccak256`, which computes Ethereum's Keccak-256 hash of a `{!rsh} Bytes(n)` or `{!rsh} BytesDyn` on every connector, with no encoding added, as needed for EIP-712 hashes.
  Both `{!rsh} keccak256` and `{!rsh} sha256` accept several values and hash their concatenated bytes, as `abi.encodePacked` does in Solidity, and an `{!rsh} Array(Bytes(32), m)` stands for its elements concatenated.
  Programs that define their own `{!rsh} keccak256` must rename it.

+ 2026/12/16: Added `{!rsh} Bytes.fromUInt`, which encodes a `{!rsh} UInt` or `{!rsh} UInt256` as a big-endian `{!rsh} Bytes(n)`, for building the inputs of hash-based protocols.
  A value that does not fit is rejected, never truncated: by the verification engine under `{!rsh} verifyArithmetic`, and otherwise at run time.

+ 2026/12/16: Added `{!rsh} Bytes.toUInt`, `{!rsh} Bytes.fromAddress`, `{!rsh} BytesDyn.length` and `{!rsh} BytesDyn.slice`, for reading and building byte strings in the formats Solidity uses.

+ 2026/12/16: Added `{!rsh} Array.range`, an array whose `{!rsh} map` and `{!rsh} reduce` compile to loops however long it is, so that a program can repeat a computation thousands of times without a contract to match.
  In such a loop, the verification engine knows that the element and index are below the array's length.

+ 2026/12/16: Added `{!rsh} thisViewSecs`, the time at which a view is read, and `{!rsh} getChainId`, the EIP-155 chain ID on Ethereum-like connectors.

+ 2026/12/16: Added `{!rsh} Contract.rawCall`, for Ethereum-like connectors, which calls a contract or account with calldata built at run time, forwards exactly the requested gas, and returns whether the call succeeded instead of reverting.
  See the `sha256-rawcall` example.

+ 2026/12/16: The verification engine now assumes that `{!rsh} UInt.max` is at least `2 ** 64 - 1` when it verifies for no particular connector, as every connector guarantees.
  It also reasons exactly about a shift right by a constant and a bitwise and with a constant of the form `2 ** k - 1`, which it previously treated as arbitrary functions.
  Some programs that previously failed to verify now verify.

+ 2026/12/11: Added a getting-started guide for verified Solidity and a curated set of examples that verify under `{!cmd} reach sol`: an escrow, ERC-20, ERC-721, an ENS-style name registry, rock-paper-scissors, tic-tac-toe, an atomic swap, a secured loan and a crowdfund.
  CI checks each of them with `scripts/check-verified-examples.sh`.
  See @{seclink("guide-verified-solidity-start")} and @{seclink("guide-verified-solidity-examples")}.

+ 2026/10/01: **Backwards Incompatible**: `{!cmd} reach sol` (`{!cmd} reachc --sol`) now always verifies arithmetic.
  Every addition, subtraction, multiplication, division, and modulus must be proven free of overflow, wraparound, and division by zero, and `{!rsh} setOptions({ verifyArithmetic: false })` has no effect in this mode.
  A program whose arithmetic might overflow now fails to compile under `--sol`, with a counterexample.
  Ordinary compiles are unchanged.
  The verification report gains `vr_verifyArithmetic`.
  See @{seclink("guide-verified-solidity")}.

+ 2026/10/01: **Backwards Incompatible**: The companion check now fails closed.
  A solc run that reports an error, exits nonzero, or produces no model-checker results for a companion source is recorded as `unknown`, which is fatal at `--companion-check=require` (the default under `--sol`).
  Previously such runs were treated as passing.
  A companion with nothing for the model checker to check now needs `--companion-check=warn`.

+ 2026/10/01: `{!cmd} reach sol` no longer leaves stale or partial artifacts.
  Previous outputs for a source are removed before compilation starts, so a parse or evaluation error, or a renamed export, no longer leaves an old `.sol` and a passing report behind.
  `verify.json` is now written last, after code generation and solc succeed, and a code-generation failure removes any partially written `.sol` and `.abi.json`.

+ 2026/10/01: Usage reporting has been removed.
  The compiler, the command-line tool, and the devnet images built from this repository no longer send usage data anywhere; `--disable-reporting` is still accepted but has no effect.
  See @{seclink("ref-usage-arg-disable-reporting")}.

+ 2026/10/01: The command-line tool's self-update now downloads the `{!cmd} reach` script from this project's repository instead of the upstream Reach site, and no longer overwrites the script if the download fails.

+ 2026/10/01: Hardened the `erc1155-companion` and `erc8001-atomic-swap` examples.
  The ERC-1155 mint can only be claimed by the recipient the admin names, and burning requires the holder's approval.
  The ERC-8001 swap works for either address order, tolerates front-run proposals and out-of-band execution, and always finishes once the intent is cancelled or expires.
  Its vendored OpenZeppelin `ECDSA` is upgraded to 4.7.3 (CVE-2022-35961).

+ 2026/07/23: Added `erc1155-companion` and `erc8001-atomic-swap` examples, which use OpenZeppelin ERC-1155 and ERC-8001 companion contracts from a Reach program.

+ 2026/07/23: Added companion Solidity contracts to verified-Solidity output.
  Hand-written `.sol` sources referenced via `{!rsh} ContractCode` are analyzed with solc's SMTChecker, gated by `--companion-check=require|warn|off`, and reported in `verify.json` (`vr_solidity`), along with every verifier boundary assumption (`vr_assumptions`).
  See @{seclink("guide-verified-solidity-interop")}.

+ 2026/07/22: Added verified-Solidity output: `{!cmd} reach sol` (and `{!cmd} reachc --sol`, or `scripts/reach-sol`) compiles a program for Ethereum only and, only if verification succeeds, emits a self-contained `.sol` file, its ABI, and a machine-readable verification report (`verify.json`).
  It needs no Docker, JavaScript runtime, or Algorand toolchain.
  See @{seclink("guide-verified-solidity")}.

+ 2026/07/22: Upgraded the toolchain to GHC 9.6.7 (Stackage LTS 22.44), solc 0.8.26, and z3 4.12.5.
  Generated Solidity is compiled with `evmVersion: paris`, so contracts avoid the `PUSH0` opcode and deploy on pre-Shanghai chains.

## 0.1.13: 2022/11 - 2023

@{verOld("0.1.13")}
It is the last version of the original Reach.

@{rcHead("0.1.13-rc.3")}

@{rcHead("0.1.13-rc.2")}

*WARNING: This release was broken and the JavaScript standard library couldn't be imported. Don't use it!*

+ 2023/02/17: Added `{!js} nextUpToTime` method for event stream objects.

@{rcHead("0.1.13-rc.1")}

+ 2023/01/18: Added `{!rsh} Bytes.concat` to ALGO connector.

+ 2022/12/23: Add more options to the `boxes` field of `{!rsh} remote.ALGO`.

@{rcHead("0.1.13-rc.0")}

+ 2022/12/19: Added `{!rsh} Map.reduceWithKey`.

+ 2022/12/19: Added `txnOrderForward` to `{!rsh} remote.ALGO`.

+ 2022/12/19: Added `{!rsh} ALGOExitMode` to `{!rsh} setOptions`.

+ 2022/12/15: Added `{!rsh} ALGO.blockSeed`, `{!rsh} ALGO.blockSecs`, and `{!js} stdlib.setAdjustTxnParams`.

+ 2022/12/14: Upgraded to PeraConnect 1.0.7 in React runner.

+ 2022/12/14: **Backwards Incompatible**: All Algorand wallets are now "bring-your-own", where the Reach standard library doesn't bundle the code, but expects to be given a reference to the corresponding library.
  Please refer to @{seclink("ref-frontends-wallets")} for more details.
  The React runner `{!cmd} reach react` still includes them, however.

+ 2022/12/14: The Algorand connector has been drastically improved and produces code that can be as much as 25% smaller.
  This is important because Algorand contracts are limited to 8KB.

+ 2022/12/05: Upgraded to Algorand node v3.12.2-stable, and indexer 2.15.0.

+ 2022/11/24: Algorand-only: Contracts now combine all minimum balance payments into a single `pay` transaction, rather than expecting many individual transactions.

+ 2022/11/23: Algorand-only: Contracts no longer check their group size, so they can be combined with other transactions in their group.
  They expect their paired transactions to be in the opposite order from before, however.

+ 2022/11/21: Added `boxes` field to `{!rsh} remote.ALGO`.

+ 2022/11/21: Algorand-only: The backend interface to deployed contracts was updated, so old contracts will not work with this version.

+ 2022/11/21: The backend interface to the compiled objects was updated, so you'll need to recompile for this release.

+ 2022/11/21: The `{!rsh} untrustworthyMaps` option has been removed, because all maps are now trustworthy.

+ 2022/11/21: The Algorand connector now uses boxes to implement maps.
  This enables support for any type as a valid map key and ensures that all maps are now trustworthy.

+ 2022/11/14: The Algorand connector now targets AVM version 8.
  This means that we use more efficient opcodes, like `switch`, `match`, and `dupn`.
  These can have a dramatic effect on code size and opcode budgets.

+ 2022/11/14: Algorand-only: The backend interface to deployed contracts was updated, so old contracts will not work with this version.
+ 2022/11/14: Algorand-only: The backend interface to the compiled objects was updated, so you'll need to recompile for this release.
+ 2022/11/14: Upgraded to Algorand node v3.12.0-beta, indexer 2.15.0-rc1, and SDK 1.23.2.
+ 2022/11/14: Upgraded to Ethers 5.7.2.
+ 2022/11/14: Upgraded to Solidity 0.8.17.
+ 2022/11/14: Upgraded to geth 1.10.26.
+ 2022/11/14: Upgraded to MyAlgoConnect 1.4.1, WalletConnect 1.8.0, and PeraConnect 0.2.3.

+ 2022/11/14: **Backwards Incompatible**: We have removed support for Conflux (previously accessed through the `CFX` connector mode).

## 0.1.12: 2022/09 - 2022/11

@{verOld("0.1.12")}

@{rcHead("0.1.12-rc.9")}

+ 2022/11/08: Added support for [AlgoSigner](https://github.com/PureStake/algosigner) as wallet fallback for Algorand.
+ 2022/11/07: The backend interface to the compiled objects was updated, so you'll need to recompile for this release.
+ 2022/11/02: Ethereum-like-only: The backend interface to deployed contracts was updated, so old contracts will not work with this version.

@{rcHead("0.1.12-rc.8")}

+ 2022/10/28: Added support for launching `{!rsh} Reach.App` via `{!rsh} new Contract`.

@{rcHead("0.1.12-rc.7")}

+ 2022/10/25: Added `{!rsh} Tuple.includes`.
+ 2022/10/25: Added `{!js} manager` optional field for `{!js} stdlib.launchToken`
+ 2022/10/25: Added `{!rsh} BytesDyn` casting from fixed-length bytes.

@{rcHead("0.1.12-rc.5")}

+ 2022/10/19: Added `{!js} ctc.appOptIn` and `{!js} account.appOptedIn`
+ 2022/10/18: Added `{!js} acc.getDebugLabel`.

@{rcHead("0.1.12-rc.4")}

+ 2022/10/12: Updated `{!js} test.chkErr` to use a regex for the expected error.
+ 2022/10/09 Added `{!rsh} opts.simNetRecv`, `{!rsh} opts.simTokensRecv`, and `{!rsh} opts.simReturnVal`.
+ 2022/10/07 Added `{!js} ctc.getEventTys`.

@{rcHead("0.1.12-rc.2")}

+ 2022/09/23: Added `{!js} ctc.getInternalState`.

@{rcHead("0.1.12-rc.1")}

+ 2022/09/19: Added `accounts` field to `{!rsh} remote.ALGO`.
+ 2022/09/15: Added `{!js} stdlib.contract`.
+ 2022/09/15: Added `{!js} new Reach(env?)`.

@{rcHead("0.1.12-rc.0")}

+ 2022/09/15: **Backwards Incompatible**:
  In 0.1.11-rc.6, we introduced the PeraWallet fallback for Algorand wallets.
  This introduced a dependency of the standard library on React, which was too onerous.
  We've removed it and thus, there is a slightly different way to enable PeraWallet as fallback.
  We apologize for this incompatibility.
+ 2022/09/14: Added `{!rsh} mixin`.
+ 2022/08/31: Upgraded to Algorand node v3.9.2, indexer 2.14.0, SDK 1.20.0.
+ 2022/08/31: Algorand-only: The backend interface to the compiled objects was updated, so you'll need to recompile for this release.

## 0.1.11: 2022/06 - 2022/09

@{verOld("0.1.11")}

@{rcHead("0.1.11-rc.10")}

+ 2022/09/08: Added `{!rsh} Contract.fromAddress`.

@{rcHead("0.1.11-rc.9")}

+ 2022/08/31: Added `rawCall` field to `{!rsh} remote.ALGO`.

@{rcHead("0.1.11-rc.8")}

+ 2022/08/29: The backend interface to the compiled objects was updated, so you'll need to recompile for this release.
+ 2022/08/29: Modified the type of `{!js} T_Bytes` in the JavaScript standard library to allow `{!js} Uint8Array`s and sometimes produce them when the bytes produced cannot be represented as a UTF-8 encoded string.
+ 2022/08/29: Added `{!rsh} Bytes.fromHex`.
+ 2022/08/25: Ethereum-like-only: The backend interface to deployed contracts was updated, so old contracts will not work with this version.
+ 2022/08/24: Added `{!rsh} StringDyn.concat` function and `{!rsh} StringDyn` cast application.
+ 2022/08/24: The backend interface to the compiled objects was updated, so you'll need to recompile for this release.
+ 2022/08/19: Added `{!rsh} StringDyn` type.
+ 2022/08/19: The backend interface to the compiled objects was updated, so you'll need to recompile for this release.
+ 2022/08/18: Added `{!rsh} BytesDyn` type.
+ 2022/08/16: Added `{!js} opts` parameter to `{!js} stdlib.transfer`.
+ 2022/08/16: Added `noVarOutput` option to `{!js} test.run`.
+ 2022/08/15: Added `{!rsh} autoTrackPublishedTokens` to `{!rsh} setOptions`.

@{rcHead("0.1.11-rc.7")}

+ 2022/08/10: Added support for exponential notation for numeric literals.
+ 2022/08/09: Added `strictPay` field to `{!rsh} remote.ALGO`.
+ 2022/08/07: The backend interface to the compiled objects was updated, so you'll need to recompile for this release.
+ 2022/08/07: Added `{!rsh} safe*` and `{!rsh} veri*` arithmetic functions, e.g. `{!rsh} safeAdd` and `{!rsh} veriAdd`.
+ 2022/08/05: Added `{!rsh} Struct.fields` and `{!rsh} Object.fields`.
+ 2022/08/04: Added `{!js} stdlib.tokensAccepted` and `{!js} acc.tokensAccepted`.
+ 2022/08/03: Added `{!rsh} isDataVariant`.

@{rcHead("0.1.11-rc.6")}

+ 2022/07/30: **Backwards Incompatible**: The `{!rsh} this` variable is removed from the scope inside `{!rsh} while` and `{!rsh} parallelReduce` syntax, except for the initialization expressions.

  We consider backwards incompatible changes to be very serious and do not introduce them lightly.
  In this case, we have observed too many programs containing major errors because they confuse `{!rsh} this`, which would refer to the _previous_ actor in these contexts with the _current_ actor.
  This confusion creates scenarios where applications are incorrectly protected: either they are overly protected, by enforcing that an actor do two things in a row; or they are under protected, by allowing anyone to perform any action after the desired actor does something else first.
  Given this danger, we are introducing this backwards incompatible change.
+ 2022/07/30: Added support for [PeraWallet Connect](https://github.com/perawallet/connect) as wallet fallback for Algorand.
+ 2022/07/30: Upgraded React to 18.2.0 in `{!cmd} reach react`.
+ 2022/07/30: Many more customization options were added to `{!js} stdlib.setWalletFallback`.
+ 2022/07/30: Added support for customize `ALGO_INDEXER_TOKEN_HEADER` in Algorand provider configuration.
+ 2022/07/30: Added support for customize `ALGO_TOKEN_HEADER` in Algorand provider configuration.
+ 2022/07/30: Added `{!rsh} Token.accepted`.
+ 2022/07/29: Allow `{!js} loadStdlib` to be called multiple times to get separate standard library instances.

@{rcHead("0.1.11-rc.5")}

+ 2022/07/22: Added support for `{!rsh} View` aliases.
+ 2022/07/22: Added `freeze`, `reserve`, and `defaultFrozen` options to `{!js} stdlib.launchToken`.
+ 2022/07/13: Added `{!rsh} Token.track`.

@{rcHead("0.1.11-rc.4")}

+ 2022/06/18: Added `{!rsh} enforce`.
+ 2022/06/18: Added `{!rsh} currentMode`.
+ 2022/06/01: Added `onCompletion` field to `{!rsh} remote.ALGO`.
+ 2022/06/01: Added @{seclink("ref-programs-consensus-new-contract")} support.
+ 2022/06/01: Added @{seclink("ref-programs-appinit-contractcode")} support.
+ 2022/06/01: The backend interface to the compiled objects was updated, so you'll need to recompile for this release.

## 0.1.10: 2022/04 - 2022/05

@{verOld("0.1.10")}

+ 2022/05/14: Added `{!cmd} reach support` sub-command.
+ 2022/05/13: Support custom violation messages for `{!rsh} invariant`s.
+ 2022/05/13: Support multiple `{!rsh} invariant`s for `{!rsh} while` loops and `{!rsh} parallelReduce`.
+ 2022/05/13: The backend interface to the compiled objects was updated, so you'll need to recompile for this release.
+ 2022/05/13: Added `{!rsh} getCompanion`.
+ 2022/05/13: Added `apps` field to `{!rsh} remote.ALGO`.
+ 2022/05/07: Added `addressToAccount` field to `{!rsh} remote.ALGO`.
+ 2022/05/05: Added support for multiple `{!rsh} .define` branches in a `{!rsh} parallelReduce`.
+ 2022/05/04: Added `.api_` branch to `{!rsh} fork` and `{!rsh} parallelReduce`.
+ 2022/05/04: Added `CHECK_EXPR` to `{!rsh} .case` in `{!rsh} fork` and `{!rsh} parallelReduce`.
+ 2022/05/04: Added `.check` to `{!rsh} publish` and API `{!rsh} call`s.
+ 2022/04/30: Added `assets` field to `{!rsh} remote.ALGO`.
+ 2022/04/28: Added `{!rsh} sqrt` and renamed old version to `{!rsh} sqrtApprox`.
  This change is backwards incompatible, but we believe that most users will prefer the new version and will want to be warned, via a compile error, that it is available.
+ 2022/04/28: The backend interface to the compiled objects was updated, so you'll need to recompile for this release.
+ 2022/04/28: Added `{!cmd} REACH_NO_WARN` environment variable.
+ 2022/04/28: Added `{!js} test` to the JavaScript standard library.
+ 2022/04/26: Add support for calling `{!rsh} API`s multiple times in a program.
+ 2022/04/26: The backend interface to the compiled objects was updated, so you'll need to recompile for this release.
+ 2022/04/22: Added `--verify-fail-once` flag to @{seclink("ref-usage-compile")} to only print the first verification failure produced by a program.
+ 2022/04/19: Added `{!js} withDisconnect` and `{!js} disconnect` to help participant frontends disconnect early from a contract.
+ 2022/04/18: Added `{!rsh} Contract.addressEq`.
+ 2022/04/18: Added `{!rsh} remote.ALGO`.
+ 2022/04/18: Ethereum-like-only: The backend interface to deployed contracts was updated, so old contracts will not work with this version.
+ 2022/04/18: The backend interface to the compiled objects was updated, so you'll need to recompile for this release.
+ 2022/04/12: Added `{!js} getTimeSecs` for converting network time to network seconds.
+ 2022/04/09: Added the `note` field to `{!js} launchToken`.
+ 2022/04/07: The backend interface to the compiled objects was updated, so you'll need to recompile for this release.
+ 2022/04/07: Added `{!rsh} UInt256` type and associated operations.
+ 2022/04/07: Algorand indexer upgraded to `2.10.0`.
+ 2022/04/07: Algorand node upgraded to `3.5.1`.

## 0.1.9: 2022/03 - 2022/04

@{verOld("0.1.9")}

+ 2022/04/06: Added support for arbitrary `{!rsh} Map` keys on Ethereum/Conflux.
+ 2022/04/05: Added support for creating overloaded `{!rsh} API` functions and calling overloaded `{!rsh} remote` functions.
+ 2022/03/30: Added `{!rsh} thisConsensusTime` and `{!rsh} thisConsensusSecs`.
+ 2022/03/30: Added `{!rsh} polyMod`, which supports `{!rsh} Bytes` and `{!rsh} Digest`s.
+ 2022/03/22: Added `{!rsh} Set.Map` field.
+ 2022/03/22: Added support for `{!js} _` in JavaScript number literals, like
  `{!js} 1_337`.
+ 2022/03/17: Removed `{!rsh} polyXor` and made `{!rsh} xor` polymorphic.
+ 2022/03/16: On Algorand, Reach will use a companion application and inner transaction calls to it to provide up to 179,200 units of computation budget.
  Each 700 costs an extra transaction fee.
  The compiler will produce a fee and resource allocation report when run with debugging enabled.
+ 2022/03/14: Algorand-only: The backend interface to the compiled objects was updated, so you'll need to recompile for this release.
+ 2022/03/14: Added `{!rsh} polyXor` and update `{!rsh} ^` to use it.
+ 2022/03/12: The backend interface to the compiled objects was updated, so you'll need to recompile for this release.
+ 2022/03/09: Added `{!rsh} _local` to `{!rsh} parallelReduce` and `{!rsh} fork`.
+ 2022/03/08: Added `{!rsh} distinct`.
+ 2022/03/07: `{!rsh} remote` objects supported on Algorand.
+ 2022/03/02: Algorand-only: Drastically reduced the cost of `{!rsh} muldiv`.
+ 2022/03/02: Algorand-only: Contract bytecode upgraded to version `6`.
  (This enables `{!rsh} API` and `{!rsh} View` functions to be called on-chain.)
+ 2022/03/02: Algorand-only: Updated the default faucet.
  If you upgrade the standard library, but do not restart your devnet, tests will fail.
+ 2022/03/02: Algorand indexer upgraded to `2.9.0`.
+ 2022/03/02: Algorand node upgraded to `3.4.2`.
+ 2022/03/02: Ethers upgraded to `5.5.4`.
+ 2022/03/02: Ethereum ERC-20 implementation upgraded to OpenZeppelin `4.5.0`.
+ 2022/03/02: Ethereum (`geth`) upgraded to `1.10.16`.
+ 2022/03/02: Solidity upgraded to `0.8.12`.
+ 2022/03/02: Z3 upgraded to `4.8.14`.

## 0.1.8: 2022/01 - 2022/03

@{verOld("0.1.8")}

+ 2022/02/28: Added `{!js} launchToken` for token minting in frontends.
+ 2022/02/25: Added support for tracking `{!rsh} Token` information—such as balance, supply, and whether its destroyed—dynamically.
+ 2022/02/25: Added `{!cmd} reach info`.
+ 2022/02/25: Removed `{!cmd} reach upgrade` (subsumed by `{!cmd} reach update`).
+ 2022/02/08: Added `{!js} balancesOf`.
+ 2022/02/06: The backend interface to the compiled objects was updated, so you'll need to recompile for this release.
+ 2022/01/29: Added `{!cmd} ALGO_NODE_WRITE_ONLY`.
+ 2022/01/28: Added `{!js} setSigningMonitor`.
+ 2022/01/27: Added `{!js} setMinMillisBetweenRequests`.
+ 2022/01/27: Added `{!js} setCustomHttpEventHandler`.
+ 2022/01/27: Added `{!js} minimumBalanceOf`.
+ 2022/01/26: Added `{!rsh} untrustworthyMaps` option to `{!rsh} setOptions`.
+ 2022/01/25: The backend interface to the compiled objects was updated, so you'll need to recompile for this release.
+ 2022/01/24: Added `{!rsh} Array.forEachWithIndex`.
+ 2022/01/20: Added `{!rsh} check`.
+ 2022/01/13: Algorand-only: The backend interface to deployed contracts was updated, so old contracts will not work with this version.
+ 2022/01/13: The backend interface to the compiled objects was updated, so you'll need to recompile for this release.
+ 2022/01/13: Added `{!js} ctc.getABI`.
+ 2022/01/08: The Algorand connector does not rely on an Algorand Node for any
  information available through an Algorand Indexer.
  This is compatible with some Algorand network providers that restrict the API
  on Algorand Nodes.
+ 2022/01/06: The analysis of cost on Algorand is more precise in the presence
  of array operations.
+ 2022/01/06: Verification of only-one-honest participant is disabled.
  This proves nothing that wasn't verified already by the other two cases and
  just takes more time.
+ 2022/01/05: Conflux devnet has been upgraded to 0.1.7.

## 0.1.7: 2021/11 - 2021/12

@{verOld("0.1.7")}

+ 2022/01/06: Added `{!rsh} getUntrackedFunds`.
+ 2021/12/31: `{!js} setQueryLowerBound` is deprecated.
+ 2021/12/28: Algorand-only: The backend interface to compiled contract objects was updated, so you'll need to recompile for this release.
+ 2021/12/23: Algorand-only: The backend interface to deployed contracts was updated, so old contracts will not work with this version.
+ 2021/12/23: Added `{!rsh} verifyMuldiv`.
+ 2021/12/23: `{!rsh} deploy` was renamed to `{!rsh} init`.
+ 2021/12/21: The backend interface to deployed contracts was updated, so old contracts will not work with this version.
+ 2021/12/21: EVM-only: The backend interface to the compiled objects was updated, so you'll need to recompile for this release.
+ 2021/12/20: Added support for `{!rsh} PAY_REQUIRE_EXPR`, which allows `{!rsh} require` claims to be made about payments.
+ 2021/12/16: Added `{!rsh} Events`.
+ 2021/12/16: The backend interface to the compiled objects was updated, so you'll need to recompile for this release.
+ 2021/12/16: The backend interface to deployed contracts was updated, so old contracts will not work with this version.
+ 2021/12/10: Added support for using Reach on Apple Silicon.
+ 2021/11/25: The backend interface to the compiled objects was updated, so you'll need to recompile for this release.
+ 2021/11/19: The backend interface to deployed contracts was updated, so old contracts will not work with this version.
+ 2021/11/19: The backend interface to the compiled objects was updated, so you'll need to recompile for this release.
+ 2021/11/17: Added `{!js} ctc.unsafeViews` and `{!js} ctc.safeApis`.
+ 2021/11/15: Algorand connector now uses the application-controlled account for the escrow account.
This means that some programs will no longer work, if they do certain things, like trying to transfer non-network tokens in the same step that they share them with the consensus, because the contract needs to opt-in.
On the other hand, some things that used to not work, now do; for example, there used to be a limit of 15 extra transactions per consensus transfer, but now the limit is 31, with 15 from the client and 16 generated by the contract.
+ 2021/11/15: Algorand-only: The backend interface to deployed contracts was updated, so old contracts will not work with this version.

## 0.1.6: 2021/10 - 2021/11

@{verOld("0.1.6")}

+ 2021/11/02: Allow `{!rsh} API`s and `{!rsh} View`s to be specified without names.
+ 2021/10/28: `REACH_CONNECTOR_MODE` no longer defaults to `ETH` when unset.

Users are instead encouraged to run [`reach config`](##ref-usage-config) to set a persistent default in their shell or supply `REACH_CONNECTOR_MODE` explicitly at the command-line and in scripts.

Attempting to `reach run|react|rpc-server|rpc-run|devnet` without setting `REACH_CONNECTOR_MODE` in one's terminal will result in an error message being shown and execution aborted.
+ 2021/10/28: Added [`reach config` subcommand](##ref-usage-config).
+ 2021/10/28: The backend interface to deployed contracts was updated, so old contracts will not work with this version.
+ 2021/10/28: The backend interface to the compiled objects was updated, so you'll need to recompile for this release.
+ 2021/10/20: Added `{!rsh} decimals` field for token minting.
+ 2021/10/18: Added APIs via the `{!rsh} API` form.
+ 2021/10/15: The backend interface to deployed contracts was updated, so old contracts will not work with this version.
+ 2021/10/15: The backend interface to the compiled objects was updated, so you'll need to recompile for this release.
+ 2021/10/15: Algorand devnet updated to versions 3.0.1 and 2.6.4

## 0.1.5: 2021/09 - 2021/10

@{verOld("0.1.5")}

+ 2021/10/15: Added `{!js} setValidQueryWindow`.
+ 2021/10/11: The Solidity compiler has been upgraded to 0.8.9.
+ 2021/10/08: The backend interface to the compiled objects was updated, so you'll need to recompile for this release.
+ 2021/10/08: `{!rsh} parallelReduce` is more strict in checking that the `msg` argument is present in the parameter list of `{!rsh} case` components, even when it is is bound to a `{!rsh} null`.
+ 2021/10/08: Added `{!rsh} getContract` and `{!rsh} getAddress`.
+ 2021/10/08: Added `{!js} ctc.getContractAddress`.
+ 2021/10/05: Added `{!rsh} Contract`. Updated `{!js} ctc.getInfo` to return a `{!rsh} Contract`.
+ 2021/10/04: Added `{!rsh} unstrict`.
+ 2021/09/25: Reach clients will detect that they are attempting to publish in a race that they cannot win and switch to listening for the publication of another.
This has the impact of frontends not being asked to sign transactions that cannot possibly succeed.
+ 2021/09/25: Added `{!rsh} didPublish()`.
+ 2021/09/24: Contracts do not store the Merkleization of the state, but store the state itself; this changes the interface to contracts, so this release cannot communicate with DApps compiled by older versions of Reach.
+ 2021/09/16: Bare integers used as time arguments will throw a deprecation warning. Use `{!rsh} relativeTime` instead.
+ 2021/09/16: The concept of deployment modes has been removed and the only available behavior is what was previously the `firstMsg` deployment mode.

If you would like the old behavior, then you'll want to create a new participant, perhaps called `Constructor`, that exists simply to run `{!rsh} Constructor.publish(); commit();`, but we expect that almost no one actually wants the old behavior exactly.
Instead, you probably want to select one of your existing participants and assign the first publication to them.
+ 2021/09/16: The backend interface to deployed contracts was updated, so old contracts will not work with this version.
+ 2021/09/16: The backend interface to the compiled objects was updated, so you'll need to recompile for this release.

## 0.1.4: 2021/09 - 2021/09

@{verOld("0.1.4")}

+ 2021/09/15: `{!rsh} muldiv` added.
+ 2021/09/08: Add `--stop-after-eval` and `--verify-timeout` options to `reach compile`.
+ 2021/08/31: Removed `{!js} getSignStrategy` and `{!js} setSignStrategy` in favor of `{!js} setWalletFallBack` and `{!js} walletFallback`.
+ 2021/08/31: Algorand devnet updated to versions 2.9.1 and 2.6.1
+ 2021/08/31: The `reach` command-line has changed:
+ All subcommands now support `-h`/`--help` switches, e.g. `reach compile --help`.
+ The `APP` argument to @{seclink("ref-usage-init")} has been removed.
+ The `reach` script now permits the use of subdirectories as arguments to certain subcommands, e.g. `reach compile dir/index.rsh`, but disallows parent directories (`..`) for reasons pertaining to Docker.
+ Devnets have been consolidated into a single Dockerized network and container topology.
+ The `--use-existing-devnet` flag has been deprecated and no longer has any effect.
+ @{seclink("ref-usage-run")} will now automatically connect to a given connector's devnet when already present.
Devnets which are not yet running will be launched as needed.
+ @{seclink("ref-usage-down")} now halts _ALL_ Dockerized Reach containers and devnets (i.e. it's no longer specific to a single project).
Non-Reach Docker services are unaffected (see @{seclink("ref-usage-docker-reset")}).
+ @{seclink("ref-usage-docker-reset")} now prompts the user for confirmation before continuing since it kills and removes _ALL_ containers (not just those related to Reach).
The `-y` or `--even-non-reach` flags may be appended for non-interactive execution.
+ An `--await-background` flag has been introduced to the @{seclink("ref-usage-devnet")} subcommand.
+ The `reach` script has been simplified such that `Makefile` and `docker-compose.yml` files are no longer integral to its function.
Accordingly, these files have been removed from @{seclink("ref-usage-scaffold")}'s output.
Authors of existing projects which contain unmodified `Makefile` or `docker-compose.yml` files are encouraged to remove them.

## 0.1.3: 2021/07 - 2021/08

@{verOld("0.1.3")}

+ 2021/08/31: Added `{!js} acc.setStorageLimit` to JavaScript standard library for Conflux.
+ 2021/08/16: Allow `{!rsh} continue` in step in some cases.
+ 2021/07/31: Added `{!js} newTestAccounts`, `{!js} waitUntilSecs`, and `{!js} getNetworkSecs` to JavaScript standard library.
+ 2021/07/31: Updated `{!js} onProgress` type in JavaScript standard library.
+ 2021/07/31: Added `{!rsh} relativeTime`, `{!rsh} absoluteTime`, `{!rsh} relativeSecs`, `{!rsh} absoluteSecs`, `{!rsh} baseWaitTime`, `{!rsh} baseWaitSecs`, and `{!rsh} lastConsensusSecs` to Reach, with support in `{!rsh} wait` and `{!rsh} .timeout`.
+ 2021/07/22: `{!js} numberToFixedPoint()` and `{!js} numberToInt()` added.
+ 2021/07/21: Renamed Ethereum devnet Docker image to `devnet-eth`.
+ 2021/07/21: Renamed connector modes to use naming convention `$NET-devnet`, rather than exposing implementation.
+ 2021/07/21: Ethereum contract bytecode verification changed to directly compare deployment data
+ 2021/07/20: `{!rsh} Array.slice()` added.
+ 2021/07/19: `{!rsh} Token.destroyed()` added.
+ 2021/07/15: Ethereum contract info (i.e. `{!js} ctc.getInfo()`) reduced to address only.
+ 2021/07/14: Algorand contract info (i.e. `{!js} ctc.getInfo()`) reduced to application id only.
+ 2021/07/14: Minted tokens must be destroyed by end of application.
+ 2021/07/14: Token minting support added to Algorand.
+ 2021/07/14: Token URL metadata increased to 96 bytes.
+ 2021/07/14: Algorand `{!rsh} digest` switched to SHA256 (to save compute cost).
+ 2021/07/14: Algorand connector updated to AVM 0.9 (TEAL version 4)
+ 2021/07/14: Algorand devnet version updated to 2.7.1, plus `DevMode` patch
+ 2021/07/14: Algorand devnet image renamed to `devnet-algo`
+ 2021/07/14: version tagged

## 0.1.2: 2020/09 - 2021/07

@{verOld("0.1.2")}

It is the last version that supports Algorand using TEAL3; if you deployed a contract on Algorand using Reach version 0.1.2, you will need to continue accessing it via the 0.1.2 version of the Reach standard library.

+ 2021/07/09: `{!rsh} .define` component added to `{!rsh} parallelReduce`
+ 2021/07/08: [Error code reference](##ref-error-codes) created
+ 2021/06/20: Token minting introduced, with implementation on ETH.
+ ... many interesting things ...
+ 2020/09/01: version tagged

## 0.1.1: 2019/09 - 2020/09

Version 0.1.1 was used prior to our documented release process.

## 0.1.0: 2019/09 - 2020/09

Version 0.1.0 was used prior to our documented release process.
