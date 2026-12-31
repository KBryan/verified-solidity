# {#guide-verified-solidity-programming} Programming guide for verified Solidity

This guide teaches you to write your own contracts for `reach sol`.
It is for developers who know Solidity, and it assumes you have [set up the compiler and verified the escrow](##guide-verified-solidity-start).

It covers how to structure a program, how to get a proof through, and what to do about the things a proof does not cover.
That last part matters most: a contract can verify and still let someone take all the money, and this guide shows one that does.

The complete programs are `examples/verified-escrow-deadline`, `examples/verified-bank` and `examples/verified-fee-splitter`.

## What a proof covers

| | Examples |
|---|---|
| **Proved, always** | Every transfer is covered by the contract's balance. The balance is zero at `exit()`. Arithmetic never overflows, underflows or divides by zero. |
| **Proved, if you state it** | Every `assert` and every loop `invariant`, such as [that per-account records add up](##vsp-map-invariants). |
| **Checked when the contract runs** | Every `check` and `enforce`, the order of the steps, the deadlines and the amounts paid in. |
| **Neither** | That the right person is paid. That the right account is credited. That anyone will act. That a payout can be received. That another contract behaves. |

Write the last row at the top of your review notes.
Everything in it needs an `assert`, a test or a design decision from you.

## From Solidity to Reach

You do not write functions that each check which state the contract is in.
You write the contract's life as one program, from deployment to `exit()`, and the compiler derives the states, the storage and the functions.

| In Solidity | In Reach |
|---|---|
| `constructor` | The first `publish`, by a `Participant` |
| External function | An `API` function, named `<API>_<function>` in the ABI |
| `view` function | A `View`, given a value with `.set` |
| `event` and `emit` | `Events`, emitted by calling them: `Log.Deposited(this, amt)` |
| State enum and `require(state == ...)` | The position in the program |
| `msg.sender` | `this` |
| `msg.value` | The amount in `.pay(...)`, or the first item an `.api_` case returns. It must be exact. |
| `require(cond, "msg")` | `check(cond, "msg")` or `enforce(cond, "msg")` |
| `mapping(address => uint256)` | `new Map(UInt)`; a lookup gives a `Maybe`, so read it with `fromSome(m[k], 0)` |
| `immutable` or storage set once | A `const` |
| Storage that changes | A loop variable, or a `Map` |
| `block.timestamp`, `block.number` | `thisConsensusSecs()`, `thisConsensusTime()` |
| `payable(to).transfer(x)` | `transfer(x).to(to)` |
| `token.transfer(to, x)` | `transfer(x, token).to(to)` |

There is no inheritance, no owner, no pause and no upgrade path unless you write one.

## A complete contract

The escrow in the getting-started guide can lock its funds forever if the buyer goes silent.
This one has a deadline.

### Declare the interface

```reach
load: /examples/verified-escrow-deadline/index.rsh
md5: 1f6739e4caa667c1a3a768be2a2f2fc1
range: 6 - 21
```

Use a `Participant` for the deployer and an `API` for every function that people or contracts will call later.
A `Participant`'s later steps appear in the ABI only under generated names such as `_reachp_1`, which are awkward to call from Solidity tooling.

### Deploy

```reach
load: /examples/verified-escrow-deadline/index.rsh
md5: 1f6739e4caa667c1a3a768be2a2f2fc1
range: 23 - 34
```

`Seller.only` runs on the Seller's own machine, and `declassify` marks a value as fit to make public.
`publish` sends the values to the chain, which for the first `publish` means deploying the contract with them.
Everything up to `commit()` then runs inside that transaction.

The line `check(window <= UInt.max, ...)` looks pointless, and at runtime it is.
It is there for the verifier, which checks the program once for honest participants and once for dishonest ones.
In the second case it does not assume that a published `UInt` is at most `UInt.max`.

### Take the deposit

```reach
load: /examples/verified-escrow-deadline/index.rsh
md5: 1f6739e4caa667c1a3a768be2a2f2fc1
range: 36 - 42
```

`call` waits for someone to call that API function.
It returns the arguments and a function, here `kDeposit`, that you call once with the return value.
`this` is the caller, so save it under a name before the next step changes it.

### Settle or time out

```reach
load: /examples/verified-escrow-deadline/index.rsh
md5: 1f6739e4caa667c1a3a768be2a2f2fc1
range: 44 - 58
```

Before the deadline only `Buyer_release` is accepted, and from the deadline on only `Anyone_refund` is.
Anyone may trigger the refund, so the money does not depend on one particular party being online.

The `assert` repeats the `check` on purpose.
See [Assert who may act](##vsp-assert-access).

## Choose the right claim

| Claim | What it does | Use it when |
|---|---|---|
| `assert(c)` | Must be proved. No runtime code. | It should follow from the program. |
| `invariant(c)` | Must be proved before the loop and after every iteration. | It should hold every time around a loop. |
| `check(c)` | Rejects the transaction if false. Assumed afterwards. | It depends on the caller or their arguments. |
| `enforce(c)` | Rejects the transaction if false. Assumed afterwards. | Only the chain can evaluate it, such as a block time, or you know it holds but the verifier cannot see why. |

Reach for `assert` first.
If it does not verify, ask whether the claim is false, in which case you have found a bug, or true for a reason the verifier cannot see.
Only in the second case turn it into an `enforce`, with a comment that gives the reason.

An `enforce` silences the verifier whether or not you are right.
If the condition can fail in a legitimate run, you have replaced a compile error with a transaction that reverts, possibly forever, with funds behind it.

## Make arithmetic verify

Under `reach sol`, every operation must be proved safe.
This fee calculation looks harmless:

```reach
load: /examples/verified-fee-splitter/index.rsh
md5: d279a1f1cb708d0e83eee8cec90413dc
range: 6 - 8
```

Without a bound on `amt` it fails with `mul overflow`.
One check at the edge fixes it:

```reach
load: /examples/verified-fee-splitter/index.rsh
md5: d279a1f1cb708d0e83eee8cec90413dc
range: 21 - 30
```

The habits that make most arithmetic verify:

+ **Bound inputs where they enter**, at `publish` or in the API's `check`, rather than at each use.
+ **Write the bound so that it cannot overflow itself.**
  Use `a <= UInt.max - b`, not `a + b <= UInt.max`.
+ **Multiply before you divide**, and bound the product by dividing the limit: `amt <= UInt.max / BPS`.
+ **Pay the remainder, not a second calculation.**
  `amt - fee` always adds up to `amt`. Two separately rounded shares may not, and the program will not verify.
+ **Keep to `UInt` arithmetic.**
  `muldiv` is not a way around the bound: wide arithmetic is supported only on Algorand.
  Without one, `muldiv` fails with `mul overflow` too.

## Loops and invariants

Any contract that accepts calls repeatedly is a `parallelReduce`.
Its variables are the contract's changing state, and each `.api_` case returns their next values.

Here is a bank with an account per depositor, written the obvious way:

```reach
const [ total ] =
  parallelReduce([ 0 ])
    .invariant(balance() == total, "balance is the total saved")
    .while(true)
    .api_(Saver.deposit, (amt) => {
      check(amt > 0, "empty deposit");
      return [ amt, (k) => {
        const now = savedBy(this) + amt;
        saved[this] = now;
        k(now);
        return [ total + amt ];
      } ];
    })
    .api_(Saver.withdraw, (amt) => {
      return [ (k) => {
        const now = savedBy(this) - amt;
        saved[this] = now;
        transfer(amt).to(this);
        k(now);
        return [ total - amt ];
      } ];
    });
```

It fails with three errors, and each needs a different response:

1. **`sub wraparound`** at `savedBy(this) - amt`.
   This is a real bug: nothing stops you withdrawing more than you saved.
   Add `check(amt <= savedBy(this), "more than you saved")`.
2. **`add overflow`** at `savedBy(this) + amt`.
   This cannot happen, because the accounts add up to what the bank holds, so none is larger than that.
   The verifier does not know it, so state it as an invariant, which [the next section](##vsp-map-invariants) explains.
3. **`balance sufficient for transfer`**.
   Your account is covered by the bank's balance for the same reason, and the same invariant proves it.

You could write an `enforce` for each instead, such as `enforce(amt <= total)`, and the program would verify.
But a bank that never debits an account would then verify too, and the invariant refuses it.

```reach
load: /examples/verified-bank/index.rsh
md5: a708e5f69f53707e086001bd74eaea44
range: 33 - 67
```

### Find the invariant

Start with the balance: one equation for the network token and one for each other token, in terms of the loop variables.
If you cannot write the equation, you are missing a loop variable.
Leave out the balance invariant and the verifier forgets the balance at the top of the loop, so every transfer fails.

Then add whatever the code after the loop, or a later iteration, relies on.
[Finding and using loop invariants](##guide-loop-invs) explains the method.

### {#vsp-map-invariants} Map invariants: every entry, and the sum

`m.all((v) => ...)` states a property of every entry in a `Map`.
The property may mention the entry, literals, values that were fixed before the loop, and loop variables.

If it mentions a loop variable, it must still hold after an iteration changes that variable, even if the iteration leaves the map alone.
This invariant is false, and it is rejected:

```reach
const [ cap ] = parallelReduce([ 1000 ])
  .invariant(balance() == 0)
  .invariant(m.all((s) => s <= cap), "all below cap")   // rejected
  .while(true)
  .api_(U.put, (v) => {
    check(v <= cap, "v fits");
    return [ (k) => { m[this] = v; k(null); return [ cap ]; } ];
  })
  .api_(U.lower, (c) => {
    check(c <= cap, "only lower");
    return [ (k) => { k(null); return [ c ]; } ];
  });
```

After `put(5)` and `lower(0)`, the map would hold 5 and the cap would be 0.
The failure is `while invariant after loop`, with the message `all below cap`.
If the cap can only rise, the same invariant verifies.
`examples/verified-crowdfund` relies on this: `pledges.all((p) => p <= raised)` holds because `raised` never falls during that loop.

Compilers built before 2026/12/19 accepted the false invariant above.
If you used one on a program with such an invariant, compile the program again.

**The number of entries.**
`m.size()` counts the entries of a `Map`, and `m.count((v) => ...)` those with a property.
Use one when each accepted call must write one new entry, as when an order or a signature may be used only once:

```reach
const ops = parallelReduce(0)
  .invariant(balance() == 0)
  .invariant(used.size() == ops, "one entry for each operation")
```

A program that forgets to write to `used`, or that accepts the same key twice, no longer verifies.
The verifier takes a count to be [at most `UInt.max`](##guide-verum-guarantees-outside), so `size` and `count` need no proof that they do not overflow.
Your own arithmetic still does, such as `ops + 1`, or an addition in the function that you give to `count`.
Releases up to 0.1.14 refuse these invariants under `reach sol`, with `add overflow`.

**`Map.sum` does not verify, but a sum can be proved.**
Under `reach sol`, an invariant such as `saved.sum() == total` fails with `add overflow`, even when it is true: the verifier cannot show that the additions inside `sum` do not overflow.
Use an addition that stops at `UInt.max` instead, and keep the total below that:

```reach
const addUp = (a, b) => b <= UInt.max && a <= UInt.max - b ? a + b : UInt.max;
const total = parallelReduce(0)
  .invariant(balance() == total)
  .invariant(saved.reduce(0, addUp) == total, "the accounts add up")
  .invariant(total < UInt.max, "the sum is exact")
```

The last invariant is needed.
Below `UInt.max` the result is the exact sum, but at `UInt.max` it could stand for a larger one.
So a deposit needs `check(amount < UInt.max - total)`.
Invariants are not in the contract, so this costs no gas.

With these, the verifier refuses a withdrawal that is not debited, and an overdraft needs no `enforce`.
It still does not see **whose** account is credited, or **who** is paid: the sum is the same.
Test that.
[`examples/verum/13-token-vault`](https://github.com/KBryan/verified-solidity/tree/main/examples/verum/13-token-vault) is a complete vault with these proofs and tests.

This works when each step changes one entry.
A transfer between two accounts changes two, and the verifier does not see that both together are at most the sum.
There, keep an `enforce` for the recipient, as `examples/verified-erc20` does.

## Deadlines

Use absolute deadlines.
Compute the deadline in the step that starts the clock, guard the sum, and pass it to the timeout:

```reach
enforce(thisConsensusSecs() <= UInt.max - window, "deadline overflows");
const deadline = thisConsensusSecs() + window;
```

+ `absoluteSecs` and `thisConsensusSecs` use `block.timestamp`.
  `absoluteTime` and `thisConsensusTime` use `block.number`.
  Do not mix them.
+ Using seconds gives warning `RW0006`, because a block's timestamp is only loosely tied to real time. Choose windows much longer than a block.
+ A view cannot call `thisConsensusSecs()`. Use `thisViewSecs()`, or return the deadline and let the caller compare.

For every step, ask what happens if nobody takes it.
If the answer is that funds stay locked, add a timeout that **anyone** can trigger and that pays a fixed address.

Warning `RW0007` finds some of these places, when no step pays the money out or when one named account must act first.
It is not a proof, and it misses others: @{seclink("guide-verum-guarantees-stuck")} lists them.

## Moving money

These are properties of the emitted Solidity.
The verifier does not report them.

### {#vsp-payouts} A recipient can refuse ether, or waste gas

`transfer(x).to(addr)` gives the recipient all the gas that is left, so a smart-contract wallet can do what it needs to when it is paid.
While it is paid, it cannot use your contract: every function that starts a step reverts, and so do the `View`s, `_reachCurrentState` and `_reachCurrentTime`.

If a recipient refuses the ether, the whole step reverts, with every other payment in it.
A recipient can also waste the gas of whoever runs the step, up to the limit that they set.

+ **Let recipients withdraw** rather than paying several in one step, so that one who cannot be paid blocks only themselves.
  `examples/verum/14-pull-auction` does this for losing bids, and proves that what it owes adds up.
+ If the only way forward is a payment to a fixed address, that address can block the contract. Choose it carefully.

Contracts compiled before 2026/12/24 give recipients only 2,300 gas, which some wallets cannot be paid with, and those that are deployed do not change.
See `examples/pay-wallets`, whose tests try each case.

### {#vsp-stray-ether} Stray ether is refused, unless it is forced

The emitted contract has no `fallback` function, so a call to a function that does not exist reverts, with or without ether.
Its `receive` function refuses ether that is sent without calling a function, before, during and after the program.
There are two exceptions, for programs that need them:

+ **During a remote call that may send ether back**: one that uses `bill` for ether, `withBill` or `{!rsh} Contract.rawCall`.
  The callee must send it without data.
+ **Between steps, until the program ends, if it uses `{!rsh} getUntrackedFunds()`.**
  Whatever arrives after the last use of it stays in the contract.

If another contract calls yours back, as some tokens do, that call reverts unless you declare its function as an `API`.

Some ether cannot be refused: what is forced in, as by `selfdestruct`, and what arrives before the deployment is complete.
It is not part of `balance()` and does not change what the program does, but it stays in the contract unless the program uses `{!rsh} getUntrackedFunds()`.
So do not compare `address(this).balance` with `balance()` in your own tools or tests.

Contracts compiled before 2026/12/24 accept stray ether and unknown functions, and those that are deployed do not change.
See `examples/stray-ether`, whose tests try each case.

### {#vsp-tokens} Choose tokens carefully

The verifier assumes that a token moves exactly the amount asked.
Reach does not support tokens that do otherwise.

| Kind of token | What happens |
|---|---|
| Returns no value from `transfer`, as USDT does on Ethereum | Works. The address must have code. |
| Returns `false` when a transfer fails | The step reverts. |
| Calls the sender or the recipient, as ERC-777 does | Works. The recipient cannot use your contract until the step ends. |
| Takes a fee on transfer | **Not supported.** The contract receives less than it recorded. The deposit succeeds and the last payout reverts. |
| Rebases | **Not supported.** The balance drifts from the recorded amount. |

A program that pays ether, or uses tokens, `remote` or `{!rsh} new Contract`, holds a lock from the start of each step until its state is saved.
Any call that would start another step reverts until then.

`View`s, `_reachCurrentState`, `_reachCurrentTime` and the generated getter of each `Map` (`_reachm_0Ref` and so on) also revert while a token, a recipient of ether or a new contract's constructor runs, because they would show the state from before the step.
They can be read during a `remote` call, where they show that old state, so a contract that you call should not rely on them.

A recipient that insists on calling back, or that refuses the token, reverts the step that pays it.

Contracts compiled before 2026/12/24 do not hold the lock during a token transfer, and those that are deployed do not change.
In a test, such a contract, proved to allow at most three claims, paid nine.
See `examples/token-safety`, whose tests try each case.

If users can choose the token, the deployer should publish a list of allowed ones, or the interface should warn about anything unknown.

Callers must `approve` your contract before any call that pays it tokens.

## Getting access control right

### {#vsp-assert-access} Assert who may act

The verifier does not know who is supposed to call a function.
Delete the `check(this == buyer)` from the first escrow, which has no `assert`, and nothing complains.

State the rule a second time, as an `assert` where the privileged action happens:

```reach
load: /examples/verified-escrow-deadline/index.rsh
md5: 1f6739e4caa667c1a3a768be2a2f2fc1
range: 45 - 50
```

Now deleting the `check` is a compile error, `only the buyer releases`.
The `check` enforces the rule and the `assert` makes sure the `check` stays.

### Record who, not just how much

Save the caller's address when they earn a right, as `const buyer = this` does, and compare against it later.
Do not take the address as an argument and trust it.

When anyone may trigger an action for someone else, pay the recorded address and not `this`.

## Calling other contracts

A `remote` call returns a value that the verifier treats as arbitrary, so your proofs hold whatever the other contract returns.
Narrow the result with a `Refine` postcondition or an `enforce`, not with a comment.
In a `.verum` file, use `enforce`; see [Calling other contracts](##guide-verum-remote).

Every such call is listed in `vr_assumptions` in `verify.json`.
Read that list in review: it is where your proof ends and your trust begins.
It also lists every payment of a non-network token, because the proofs assume that the token's balances do not overflow.
[The interop guide](##guide-verified-solidity-interop) shows how to have solc's SMTChecker check a companion contract that you wrote yourself.

`digest`, `sha256` and `keccak256` are arbitrary functions to the verifier, and are not listed.

## Read a failure

Each failure names a theorem, a message and a line, then gives values that break it.
Start with the message:

| Message | Usual cause | Usual fix |
|---|---|---|
| `add overflow`, `mul overflow` | An unbounded input | Bound it where it enters |
| `sub wraparound` | No check that there is enough | `check(b <= a)`: often a real bug |
| `balance sufficient for transfer` | A missing balance invariant, or an amount read from a `Map` | Add the invariant, or `enforce(amt <= total)` |
| `balance zero at application exit` | A path that forgets to pay, or a rounding remainder | Pay out the rest |
| `while invariant after loop` | A case returns the wrong next value, or the invariant is false | Compare each `return` with the payments in its case |

Values in the witness such as `UInt.max = 1` are normal: the verifier picks small numbers.
See [how to read verification failures](##how-to-read-verification-failures) for the format.

While you iterate, `reachc --sol --verify-fail-once index.rsh` stops at the first failure.
If a theorem times out rather than failing, simplify it before you raise `--verify-timeout`: nonlinear arithmetic, such as multiplying two variables, is the usual cause.

## {#vsp-mutate} Test the proof by breaking the program

"No failures" tells you that your claims hold, not that you claimed enough.
To find out, break the program on purpose and see whether the compiler notices.

These are real results for the guide's three examples:

| Change | Result |
|---|---|
| Escrow: delete the refund's `transfer` | Caught: `balance zero at application exit` |
| Escrow: pay the Seller `price - 1` | Caught: `balance zero at application exit` |
| Escrow: delete `check(this == buyer)` | Caught, only because of the `assert` |
| Escrow: send the refund to the **Seller** | **Verifies** |
| Bank: delete the check on withdrawals | Caught: `sub wraparound` |
| Bank: return `total` unchanged after a withdrawal | Caught: `balance is the total saved` and `the accounts add up` |
| Bank: pay withdrawals to the **Deployer** | **Verifies** |
| Bank: credit deposits to the **Deployer** | **Verifies** |
| Bank: never debit the account | Caught, only because of the invariant about the sum: `the accounts add up` |
| Bank: the same, with an `enforce` and no such invariant | **Verifies** |
| Fee splitter: allow a 200% fee | Caught: `the fee never exceeds the payment` |
| Fee splitter: subtract the fee twice | Caught: `holds no funds` |

Look at the last two rows.
In a bank that never debits an account, one saver can withdraw their deposit over and over until the bank is empty.
Without the invariant every theorem still holds: each withdrawal is covered, and the balance always equals `total`.

The pattern is general.
The verifier follows the totals that you state, and it does not follow whose money it is.
For each mutation that survives, add an `assert` if the property can be stated, and a test if it cannot.

## Test the emitted contract

Use Foundry for what the proof leaves out: payees, per-account records, deadlines from the caller's side, and real tokens.
If the program is written in Verum, most of these [tests can be in Verum](##guide-verum-tests) too.

This is the core of `examples/verified-bank/foundry-test/Deploy.t.sol`, after two savers have deposited random amounts:

```solidity
vm.prank(alice);
require(bank.Saver_withdraw(out) == dA - out, "returned balance");
require(bank.Bank_savedBy(alice) == dA - out, "alice is debited");
require(bank.Bank_savedBy(bob) == dB, "bob is untouched");
require(alice.balance == out, "alice is paid");
require(address(bank).balance == bank.Bank_total(), "total");

vm.prank(alice);
(bool ok,) = address(bank).call(abi.encodeWithSignature("Saver_withdraw(uint256)", dA - out + 1));
require(!ok, "no withdrawal beyond the account");
```

It fails on a bank that pays or credits the wrong account, which the verifier accepts.

**Constructor arguments.**
The constructor takes one tuple: a time check, for which `0` means none, and then the first `publish`'s values in order.
The escrow's is `T4(0, price, window)`.
The fields have no names in the ABI, so two `UInt`s in the wrong order will deploy without complaint: read the values back through a `View`.
Struct names such as `T4` are generated and can change when you edit the program.

**Reverts.**
Failures revert with `ReachError(uint256)`, not with your message.
`index.main.errors.json` gives the message and the line of your program for each number:

```cmd
$ jq '.errors[] | select(.number == 21)' build/index.main.errors.json
```

For the bank, that prints the message `more than you saved`.

The numbers change between builds, so frontends must decode them with the table from the same build.
See [the table of errors](##guide-verified-solidity-errors).

**After `exit()`** every API function and view reverts, so do not rely on a view to show a finished contract's result.
Emit an event instead.

## Build and deploy

1. Compile with the pinned tools, and commit or archive `index.main.sol`, `index.main.abi.json`, `index.main.errors.json` and `index.main.verify.json` together.
2. Gate the pipeline on the report, not only on the exit status:

   ```cmd
   $ jq -e '.vr_verified and .vr_verifyArithmetic and .vr_theoremCount > 0 and (.vr_assumptions | length == 0)' build/index.main.verify.json
   ```

   Drop the last condition if you call other contracts or accept tokens, and review the list instead.
   On GitHub, [an action](@{REPO}/tree/main/action) does this with a pinned release, and fails on any assumption that you have not allowed by name.
3. Use the same settings in your own tooling: solc 0.8.26, `evm_version = "paris"`, and the optimizer on. Large contracts exceed the 24 KB limit without it.
4. Run the Foundry tests against the exact `.sol` you will deploy.
5. Deploy to a testnet, read every `View`, and take every path to `exit()`, including the timeouts.
   For a Verum program that publishes nothing at deployment, `scripts/verum-testnet.sh` verifies it and deploys it to Base Sepolia; see `examples/verum/README.md`.
6. Never edit the emitted `.sol`. The proof is about the program it came from.

If several programs or checkouts share work, set `REACH_SMT_CACHE` to a directory to reuse the solver's answers.
The compiler trusts what it finds there, so do not use a shared or downloaded cache for a release build.
Verify one with `--no-smt-cache`, which ignores the cache; `vr_cache` in `verify.json` records that.

## Review checklist

**Claims**

+ Is there a balance invariant for every token in every loop?
+ Does every `enforce` have a comment saying why it cannot fail in a legitimate run?
+ Does any claim depend on the sum of a `Map`? [Prove it](##vsp-map-invariants), or say which `enforce` and which test cover it. A proof of the sum does not say whose account changed.
+ Is every access rule stated as both a `check` and an `assert`?
+ Which mutations survive, and which test catches each one?

**Money**

+ Is every payee the one you intend, on every path?
+ Can any single recipient, by refusing payment, block someone else?
+ Which tokens are allowed, and does any of them charge fees or rebase?

**Liveness**

+ Does the compiler give warning `RW0007`, and is each entry in `vr_stuckFunds` intended? An empty list proves nothing.
+ For each step, what happens if nobody takes it?
+ Can anyone trigger each timeout?
+ Is every path to `exit()` tested?

**Trust**

+ Is every entry in `vr_assumptions` understood?
+ What can the deployer choose, and what could a malicious deployer do with it?

A proof does not replace an audit.
It lets the auditor spend their time on this list instead of on overflow and unpaid balances.

## Where to go next

+ [Verified Solidity examples](##guide-verified-solidity-examples): tokens, games, a registry and DeFi contracts to adapt.
+ [Verified Solidity output](##guide-verified-solidity): the report format and the compiler's guarantees.
+ [Verified Solidity interop](##guide-verified-solidity-interop): companion contracts in Solidity.
+ [The language reference](##ref-programs): every statement and expression.
