# {#guide-verum-tests} Testing contracts in Verum

The verifier proves the claims that you state.
It does not prove that the right account is paid, that you named the right account, or that money can leave.
Test those things.

You can write the tests in Verum, in a file whose name ends with `.test.verum`, and run them with `reachc --test`.
They run on the contract that the compiler emits, and you need no Solidity.

You need:

+ `reachc` 0.1.20 or later, with `z3` and `solc`.
  Tests with [parameters](##guide-verum-tests-random), and `publish` and `timeout`, need a later version than 0.1.20.
+ `forge`, from [Foundry](https://getfoundry.sh), which runs the tests.

**Tests are examples, and not a proof.**
They say nothing about the cases that they do not try.

## {#guide-verum-tests-first} A first test

`examples/spending-limit-verum/index.verum` is a treasury.
Its owner chooses a spender, who can pay anyone, up to a limit in each period.
These are the first lines of its tests:

```
load: /examples/spending-limit-verum/index.test.verum
md5: 0ea8e767a5cdc32611770d8e634df542
range: 8-40
```

+ The import names the program that is tested.
  A test file has only imports, `let` and functions.
+ Each function whose name starts with `test_` is a test.
  It begins with new contracts and with accounts that have no ether.
+ The other functions, such as `start`, are helpers.
  Their parameters need types, and so do their results, unless they have none.
  `App` is the type of a deployed contract.
  If the file tests several contracts, use the name of each instead, such as `Treasury.main`.

Run them in the directory of the example:

```cmd
$ reachc --test index.test.verum
```

The command verifies each program that the file imports.
If one does not verify, no test runs.
Then it runs the tests on the bytecode that the verification report is about:

```
Verifying index.verum
index.verum: verified, 161 claims proved
ok    test_only_the_spender_spends
ok    test_nobody_else_spends
ok    test_two_payments_count_together
ok    test_the_limit_counts_the_whole_period
ok    test_never_more_than_it_holds
ok    test_payments_are_exact
ok    test_closing_is_final
ok    test_a_bad_deployment_is_refused
ok    test_a_period_that_never_ends
Tests with parameters had 256 random values each, from seed 1.
9 of 9 tests passed. Tests are examples, and not a proof.
```

It exits with 0 if all tests pass, 1 if one fails, and 2 if they did not all run.

## {#guide-verum-tests-why} What a test finds

In the program, change `transfer amount to to` to `transfer amount to Owner`.
Each payment now goes to the owner, and not to the shop.
All 161 claims still hold, because the same amount leaves the treasury.
The tests notice, and this is the first of the four that fail:

```
FAIL  test_only_the_spender_spends (index.test.verum:37)
      the shop is paid
      left:  0
      right: 30
```

The first line has the place in the test file, and the second has the label of the `expect` that failed.
For a comparison, `left` and `right` are the values of its two sides.

## {#guide-verum-tests-functions} What tests can use

| Function | Meaning |
|---|---|
| `account("name")` | An account, which starts with no ether. The same name is always the same account. |
| `deploy(P.main, who, { published }, { pay: n })` | Deploys the program that is imported as `P`. `who` takes the first step, and the record has the names that this step publishes, or is `{}`. |
| `send(app.Api.f(x), { from: who, pay: n })` | Calls an `api` function, which must accept, and gives its answer. |
| `refused(app.Api.f(x), { from: who, pay: n }, "reason")` | The contract must refuse the call, and for this reason. |
| `publish(app.Bob, { published }, { from: who, pay: n })` | A [later step](##guide-verum-tests-steps) of the participant `Bob`, which must be accepted. |
| `timeout(app, { from: who })` | The step that is possible after a time limit, which must be accepted. |
| `refused(deploy(...), "reason")` | The same as `refused` above, for a deployment, and so for `publish` and `timeout`. |
| `app.View.f(x)` | Reads a view, also one that is a value: `app.View.f()`. |
| `expect(c, "label")` | Fails the test if `c` is false. |
| `balance(x)` | The ether of an account or of a contract. |
| `now()` | The block number. |
| `wait(n)`, `waitSecs(n)` | Moves on by `n` blocks, or by `n` seconds. |
| `digest(x, y)` | The same as in a program. |

Leave out `pay` if nothing is paid, and the last argument of `deploy` too.
A sender gets what they pay just before the call.
So `balance(shop)` is what the shop received, and not what it had for paying.

Tests also have `let`, `if`, arithmetic, comparisons, `and`, `or`, `not`, `UInt.max` and tuples.
Their values are of type `UInt`, `Bool`, `Address`, `Digest`, `Bytes(n)` up to `Bytes(32)`, `()`, or tuples of these.
If a sum in the test itself overflows, the test fails.

## {#guide-verum-tests-refused} Why a call is refused

`refused` needs the reason, because a call can be refused for another one than you think.
A test that a stranger cannot withdraw would otherwise also pass if only the amount was wrong.

The reason is the message of the `check`, the `enforce` or the other rule that refuses the call.
Some reasons come from the compiler, such as ``the `allowing` rule of Spender.spend`` and `verify network token pay amount`, for a wrong payment.

This test expects the limit to refuse a payment, but the treasury is empty:

```verum
fn test_wrong_reason() {
  let app = deploy(Treasury.main, owner, { spender, limit: 100, period: 10 })
  refused(app.Spender.spend(shop, 101), { from: spender }, "over the limit for this period")
}
```

So it fails, with the real reason and its line in the program:

```
FAIL  test_wrong_reason (index.test.verum:8)
      `Spender.spend` was refused for another reason: not enough in the treasury (index.verum:39)
      the test expects:  over the limit for this period
```

If the contract has no such reason at all, no test runs, and the message lists the reasons that it has.
That is a quick way to find them.

## {#guide-verum-tests-steps} Steps of participants and time limits

In `examples/verum/05-coin-toss/index.verum`, Alice commits to a bit, Bob guesses it, and Alice opens her commitment.
None of these steps is an `api`, so its tests use `publish`:

```
load: /examples/verum/05-coin-toss/index.test.verum
md5: b6be7b07aa2bb6e9adcaa03f41396767
range: 5-33
```

+ `publish` names the participant and what the step publishes, as in the program.
  A step that publishes nothing has `{}`, also if it `pays`.
+ If several steps fit, the contract takes the one that it waits for.
  If it waits for another step, it refuses the call, and the reason is `state check`.
+ The first step is always `deploy`.

If Bob never guesses, a time limit lets the contract end.
`timeout` takes the step that is possible then:

```
load: /examples/verum/05-coin-toss/index.test.verum
md5: b6be7b07aa2bb6e9adcaa03f41396767
range: 63-72
```

+ `timeout` before the limit and `publish` after it have the same reason, `timeout check`.
+ `timeout` is for a step that publishes nothing, such as `closeTo`.
  If the step after the limit publishes something, use `publish`.

Test the silence of each player, one block before the limit and at it.
A stake that nobody can get out is lost.

## {#guide-verum-tests-random} Random values

A test with parameters runs on random values of them:

```
load: /examples/spending-limit-verum/index.test.verum
md5: 0ea8e767a5cdc32611770d8e634df542
range: 42-56
```

+ A refinement says which values the test is for.
  It must be the whole type of a parameter.
  If too few values fit it, the test fails and says so.
  The values can repeat, so a narrow refinement such as `n == 5` passes with one value, again and again.
+ Each test gets 256 sets of values, or as many as `--runs N` says.
+ They are the same on each run, unless `--seed N` chooses others.
+ A random `Address` is an account without ether.
  It is never a contract, and never one of the first 65,536 addresses.
  So test the address 0 yourself, if it matters.

A failure also shows the values.
With the wrong payee from [above](##guide-verum-tests-why):

```
FAIL  test_two_payments_count_together (index.test.verum:52)
      the shop has both
      left:  0
      right: 64
      with first = 0
      with second = 64
```

## {#guide-verum-tests-what} What to test

+ **Who is paid**, and how much, on every path to the end.
+ **Whose account changes**, and that the others do not.
+ **Who is refused**: a stranger, and each participant who has no right to act.
+ **The edges**: exactly the limit and one more, one block before a deadline and at it, nothing and `UInt.max`.
+ **That money can leave**, also if somebody does nothing.

Compute what you expect yourself.
A test cannot call the functions of the program, because comparing the program with itself shows nothing.

To check your tests, make a mistake in the program that still verifies, as above, and see that a test fails.

## {#guide-verum-tests-limits} What is not supported

Whatever tests do not support is refused with its line, before anything runs.
It is never skipped.
For these, write [Foundry](https://getfoundry.sh) tests in Solidity:

+ cases of a participant in a `fork` or a `reduce`;
+ tokens, events, and other contracts, such as a recipient that refuses ether;
+ random sequences of calls;
+ data types, arrays, records as values, and `match`;
+ Algorand.

`examples/spending-limit-verum/foundry-test` tests the same treasury in Solidity, with random sequences of payments.

## {#guide-verum-tests-ci} In CI

Run the tests next to the build that you deploy:

```cmd
$ reachc --test index.test.verum
$ reach-sol --no-smt-cache index.verum
```

Treat 2 as a failure too: it means that tests did not run.
The report of the second command says what was proved, and what was assumed; see @{seclink("guide-verified-solidity")}.

The options are in the reference of the [compiler's command line](##ref-usage-compile).
