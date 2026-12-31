# Video 3: Your first program

**Length:** about 7 minutes.
**The one idea:** break it, and the compiler stops you; fix it, and it proves the fix.

## 1. Set up

**Screen:** type:

```sh
mkdir -p ~/hello-verum && cd ~/hello-verum
```

Open `index.verum` in an editor, next to the terminal.

> We are going to write a contract that shows a greeting, and answers one wave.
> Then we will break it on purpose.

## 2. Write it

Type `programs/1-hello.verum` a piece at a time, and say each part as it appears.

**Screen:**

```verum
verum 0.1
// The smallest useful contract: it shows a greeting, and answers one wave.
```

> Every file starts with the version of the language.

**Screen:**

```verum
protocol main {
  setOptions({ connectors: [ETH] })
}
```

> A contract is a protocol: a series of steps that happen in order.
> This option says that we are compiling for Ethereum.

**Screen:** inside the protocol, add:

```verum
  participant Host { }
  api Guest by anyone { wave: () -> UInt }
  view Hello { greeting: Bytes(12) }
```

> Next, who is involved.
> The Host is a participant, an account with a part in the story. Ours will deploy the contract.
> Guest is an API: functions that people can call. This one is called wave, takes nothing, and returns a number.
> Look at "by anyone". Verum makes you say who may call each API, so you cannot forget to decide.
> And a view is something anybody can read for free. Ours is a greeting, twelve bytes long.

**Screen:** add a blank line and the steps:

```verum
  Host publishes () { Hello.greeting = "Hello, Verum" }
  call Guest.wave() as answer { answer(42) }
```

> Now the steps.
> First, the Host publishes. That is the deployment, and it sets the greeting.
> Then the contract waits for one call to wave, and answers forty-two.
> After that the protocol is over. A second wave is refused, and I did not write any code to say so. It follows from the order of the steps.

## 3. Compile it

**Screen:** save, then type:

```sh
verumc --sol index.verum
```

```
  Verifying when ALL participants are honest
  Verifying when NO participants are honest
Checked 5 theorems; No failures!
```

> Five theorems, no failures.
> It checks everything twice: once supposing that everyone uses the contract as you intended, and once supposing that nobody does.

**Screen:** type `ls build`:

```
index.main.abi.json
index.main.errors.json
index.main.sol
index.main.verify.json
```

> We have four files.
> The Solidity contract, which works with the tools you already use.
> Its ABI.
> A list that explains the contract's error numbers.
> And the verification report.

**Screen:** open `build/index.main.sol` and search for `Guest_wave`.

```solidity
  function Guest_wave() external payable returns (uint256) {
```

> Here is our wave function, in plain Solidity. The file is long, because it includes a small library, but you do not have to edit it.

**Screen:** open `build/index.main.verify.json` and highlight `"vr_verified": true`.

> And here is the report. It says verified: true, so a script can check that before it deploys anything.

## 4. Break it

**Screen:** change the last step to:

```verum
  call Guest.wave() paying 5 as answer { answer(42) }
```

> Now let us charge for a wave. Five wei. Two words, and it reads perfectly well.
> Pause here if you like: what is wrong with it?

**Screen:** run `verumc --sol index.verum` again.

```
Verification failed:
  when ALL participants are honest
  of theorem: assert
  msg: "balance zero at application exit"
  at ./index.verum:12:6:application
```

> It fails. Let us read it.
> The message: "balance zero at application exit". When the contract ends, it must hold nothing.
> The place: line twelve. That is the closing brace of the protocol, which is where our contract ends.
> So: five wei come in, nothing sends them out, and the contract is over. That money would be stuck forever.

**Screen:** type `ls build`:

```
index.main.verify.json
```

> And look at the build folder. The Solidity is gone, even the version from before. Only the report is left, and now it says verified: false.
> You cannot deploy this by accident, because there is nothing to deploy.

## 5. Fix it

**Screen:** change the last step to:

```verum
  call Guest.wave() paying 5 as answer {
    transfer 5 to Host
    answer(42)
  }
```

> The fix is to send the money somewhere. Transfer five to the Host, and then answer.

**Screen:** run `verumc --sol index.verum` again.

```
Checked 7 theorems; No failures!
```

> Seven theorems, no failures.
> There is more to prove now that money moves, including that the contract really has five wei when it sends them.
> And the Solidity is back.

## 6. Close

**Screen:** the finished program.

> That is the whole loop: write, compile, read the failure, fix.
> I did not write a test to find that bug, and I did not have to suspect it was there.
> Remember that the compiler proves these rules, and not that five wei is the right price. That part is yours.

**Screen:** type, but do not run:

```verum
fn average(a: UInt, b: UInt) -> UInt = (a + b) / 2
```

> One to think about until next time.
> This function takes the average of two numbers. It is in plenty of textbooks, and Verum will not accept it in a contract that lets callers choose the numbers.
> Next time, we find out why.

## For the description

- The programs: `https://github.com/KBryan/verified-solidity/tree/main/examples/verum`
- Next topic: `examples/verum/02-calculator`, with `rejected-average.verum`
