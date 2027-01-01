# Video 1: What Verum is

**Length:** about 2 minutes.
**The one idea:** no proof, no contract.

## 1. The trap

**Screen:** `programs/2-trapped.verum`, open as `index.verum`. Highlight `paying 5`.

> Here is a very small smart contract.
> Someone calls it, pays five wei, and gets an answer back.
> It looks fine. It is not.
> Nothing in it ever sends that money out, so once it is paid in, it is gone for good.

**Screen:** run `verumc --sol index.verum`. Highlight the message, then the exit.

```
  msg: "balance zero at application exit"
```

> This compiler noticed.
> It says that the contract can end while it still holds money.
> And it did not just warn me: it refused to write the contract at all.

## 2. The idea

**Screen:** title card, "Verum". Then a simple diagram: `index.verum` → proofs (Z3) → Solidity. A cross on the second arrow when a proof fails.

> This is Verum, a small language for smart contracts.
> You write a Verum file. The compiler turns the rules it must obey into mathematical statements, and gives them to a theorem prover called Z3.
> If every proof passes, you get ordinary Solidity, an ABI, and a report of what was proved.
> If one fails, you get an explanation, and no Solidity.

> You do not write those proofs, or a specification, to get the basics.
> Every program is checked for three things.
> Arithmetic cannot overflow or divide by zero.
> The contract never pays out more than it holds.
> And no money is left behind when it ends.

## 3. What it does not do

**Screen:** two short lines of text: "Does it do what you meant?" and "Will someone make the next call?"

> Now, what it does not prove.
> It cannot know what you meant. If you pay the wrong person, correctly, that can still pass.
> And it does not promise that anybody ever makes the next call. If your contract waits for someone who never comes back, the money waits too.
> So you still need to think, test and review. You just start from a much better place.

## 4. Next

**Screen:** end card with the link to the repository, `github.com/KBryan/verified-solidity`.

> In the next video we install the compiler, and then we write this contract from scratch, break it, and fix it.
