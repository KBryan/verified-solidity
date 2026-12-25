# {#tut-verum} Rock, Paper, Scissors in Verum

This tutorial builds a game of rock, paper, scissors for a wager, in [Verum](##guide-verum), in five steps.
Each step is a complete program that compiles and verifies, and each adds one idea:

1. [The shape of the game](##tut-verum-1): participants, publishing, paying and transferring.
1. [One round](##tut-verum-2): functions, enumerations and compile-time checks.
1. [A secret hand](##tut-verum-3): commitments, and proving what a participant cannot know.
1. [Deadlines](##tut-verum-4): timeouts, so that a player who stops responding forfeits.
1. [Play until someone wins](##tut-verum-5): loops and their invariants.

Along the way, you will see the verifier reject three plausible mistakes, and learn to read why.

You need the compiler, as in [Getting started](##guide-verified-solidity-start).
Each step's program is in the repository, in `examples/rps-1-setup-verum` through `examples/rps-5-loop-verum`.
Compile one from the repository root with:

```cmd
$ reachc examples/rps-1-setup-verum/index.verum
```

Use `reach-sol` instead of `reachc` to emit verified Solidity; every step verifies under both.
If you built the compiler from source, use `REACH_DOCKER=0 ./reach compile` and `REACH_DOCKER=0 ./reach sol`.

## {#tut-verum-1} The shape of the game

Alice deploys the contract and stakes a wager, and Bob matches it.
For now, nobody plays: Alice takes both stakes back.

```
load: /examples/rps-1-setup-verum/index.verum
md5: d9a4e430483d584c2178fbd7fd98025a
```

+ Line 1 names the language version.
+ Line 6 starts the protocol: the steps of the game, in the order they happen.
+ Line 7 targets Ethereum.
+ Lines 8–13 declare the participants and their *interact interfaces*: what each one's frontend supplies or is told.
  Alice's frontend supplies `wager`, in wei.
  Bob's frontend is shown the wager through `acceptWager`, which returns nothing, `()`.
+ Line 15 runs on Alice's machine only.
  `interact.wager` is private to her; `reveal` makes it public, so that she can publish it.
+ Line 16 is the first step on chain: Alice publishes the wager and pays it into the contract.
+ Line 18 shows Bob the wager.
  An honest Bob's frontend could refuse here, by raising an error, if the wager is too high.
+ Line 19 is Bob's step: he pays the same amount.
  The block after it runs in the contract, once his payment arrives.
+ Line 20 sends both stakes to Alice.

You never write the bookkeeping between steps, such as committing a transaction or ending the program.
The compiler inserts it from the protocol's structure, so it cannot be forgotten or misplaced.

Compile it, and the verifier checks 12 theorems, among them that every transfer is covered by the contract's balance, and that the balance is zero when the program ends:

```
Checked 12 theorems; No failures!
```

### Arithmetic is verified too

`2 * wager` on line 20 could overflow in principle.
It does not here, and the verifier knows why: both stakes are in the contract's balance by then, and a balance always fits in a `UInt`.
Compute the same product one step earlier, when only Alice's stake is held, and the proof fails:

```verum
  Alice publishes wager paying wager {
    let doubled = 2 * wager
  }
```

```
Verification failed:
  when ALL participants are honest
  of theorem: assert
  msg: "mul overflow"
  at ./index.verum:17:20:application

  // Violation Witness

  const UInt.max = 18446744073709551616;

  const wager/71 = "Alice".interact.wager;
  //    ^ could = 9223372036854775809
  //      from: ./index.verum:9:7:property binding
...
Checked 14 theorems; 2 failures (and 1 omitted repeats) :'(
```

The witness is a counterexample: a wager just over half of `UInt.max` doubles past it.
Verum checks overflow, underflow and division by zero on every compile; there is no way to turn it off.
See [how to read verification failures](##how-to-read-verification-failures) for the rest of the format.

## {#tut-verum-2} One round

Now the players play.
First, the rules, written once at the top level:

```
load: /examples/rps-2-hands-verum/index.verum
md5: a905730b597295fba586b91ca544a7cc
range: 1-29
```

+ Lines 5–6 use `makeEnum`, from Reach's standard library, to name the three hands and the three outcomes.
  Each line binds a predicate (`isHand`) and the values (`ROCK`, `PAPER` and `SCISSORS` are `0`, `1` and `2`).
+ Lines 9–13 are functions.
  Their parameter and result annotations are checked at every call and return.
  `if` is an expression, so `winner` is one.
+ Lines 16–24 are checked when the program compiles: if any line of the outcome table were wrong, the compile would fail.
+ Lines 26–29 declare an interface that both participants include with `..Player`.

The protocol adds a round:

```
load: /examples/rps-2-hands-verum/index.verum
md5: a905730b597295fba586b91ca544a7cc
range: 30-71
```

+ Lines 48–53: Alice gets her hand from her frontend and publishes it.
  `check` on line 50 is a promise of the honest frontend: it refuses to go on with an invalid hand.
  `checking` on line 53 is enforced by the contract: a publication that fails it is rejected.
  Write both: the first stops an honest participant early, and the second stops a dishonest one.
+ Lines 55–60: Bob does the same.
+ Lines 61–67 decide the outcome and pay out: the winner takes both stakes, and a draw returns each one.
+ Line 70 tells both frontends the outcome.

This program verifies, and it is still a bad game.
Alice publishes her hand on line 52, before Bob chooses his, so Bob can always win.

### Say what Bob must not know

Verum lets you state that as a theorem.
Add this line just before `at Bob {`, at line 55:

```verum
  unknowable(Bob, Alice(handAlice))
```

It says: at this point, Bob cannot know Alice's `handAlice`.
The verifier disproves it:

```
Verification failed:
  of theorem unknowable("Bob", handAlice/381)
  at ./index.verum:55:11:application
  Bob knows of handAlice/381 because it is published.
...
Checked 34 theorems; 1 failures :'(
```

## {#tut-verum-3} A secret hand

The fix is a *commitment*.
Alice publishes a digest of her hand and a random salt.
Bob plays in the clear.
Then Alice reveals the hand and the salt, and the contract checks that they match the digest.

```
load: /examples/rps-3-secret-verum/index.verum
md5: fe16fc9e0829caf955af4c13d0457d73
range: 50-82
```

+ The `Player` interface now includes `..hasRandom`, which gives each frontend a source of randomness for the salt.
+ Lines 50–55 run on Alice's machine.
  `makeCommitment` returns the commitment and the salt.
  A name that starts with `_` is a secret: it can only be used in its participant's `at` blocks, and the compiler refuses to publish it, so only the commitment is revealed.
+ Line 56 publishes the commitment, which tells Bob nothing about the hand.
+ Line 59 is the theorem from the last step, now about both secrets, and this time it verifies.
+ Lines 67–72: after Bob has played, Alice reveals her salt and hand.
+ Line 73, `checkCommitment`, rejects a reveal that does not match the commitment, so Alice cannot change her hand after seeing Bob's.

## {#tut-verum-4} Deadlines

The game is fair now, but it can get stuck.
If Bob never matches the wager, Alice's stake stays in the contract.
Worse, once Alice sees Bob's hand she knows whether she has lost, and she can refuse to reveal, which keeps both stakes locked forever.
The verifier proves that funds are never created or lost, but not that anyone keeps playing.
For that, each step gets a deadline:

```
load: /examples/rps-4-timeouts-verum/index.verum
md5: 6a362f8acc969a6ce5e72d96c7a001d9
range: 46-72
```

+ Alice's frontend now also supplies `deadline`, the number of blocks a player has to act, and the interface gains `informTimeout`.
+ Bob's `acceptWager` is now shown the deadline as well as the wager, on line 68.
  Alice chooses the deadline, so Bob's frontend must be able to refuse one too long to wait for: a deadline of a million years would let Alice lock his stake as surely as no deadline at all.
+ Line 46 defines a function inside the protocol, `informTimeout`, which tells both frontends that the game ended early.
  `each [Alice, Bob] { ... }` runs the block on each participant's machine.
+ Line 56 bounds the deadline.
  The verifier puts no upper bound on a published value, so without it, `UInt.max - deadline` on line 62 fails verification with `sub wraparound`.
+ Lines 61–64 compute each step's deadline from the time of the last consensus step.
  `enforce` is checked when the contract runs, and the verifier then knows that the addition on line 63 cannot overflow.
+ Line 69 is Bob's payment with a deadline: `within absoluteTime(bobBy) else closeTo(Alice, informTimeout)`.
  If Bob has not paid by `bobBy`, Alice may end the game instead: `closeTo` has her publish, sends her the balance and runs `informTimeout`.

Every later step gets the same clause, naming the other player, who may close the game and take the balance if this one stalls:

```
load: /examples/rps-4-timeouts-verum/index.verum
md5: 6a362f8acc969a6ce5e72d96c7a001d9
range: 95-103
```

Now a player who stops responding forfeits both stakes once the deadline passes, so stalling does not pay, provided the deadline is one both players accepted.

## {#tut-verum-5} Play until someone wins

A draw should not end the game: the players should play again.
Verum has no mutable variables, so a repeated step is a loop over an explicit state:

```
load: /examples/rps-5-loop-verum/index.verum
md5: a49c7af226dd3b0fc677a942ad8521ae
range: 70-107
```

+ Line 71 starts a loop whose state is `outcome`, initially `DRAW`.
+ Line 72 is the loop invariant: what is true each time the loop is about to test its condition.
+ Line 73 repeats the round while the outcome is a draw.
+ Line 102, `next`, ends the round and gives the state its next value.
+ After the loop, the condition is false and the invariant holds, so line 105 can assert that someone won, and line 106 pays the winner.

The verifier does not run the loop.
It knows only what the invariant says, both after a round and after the loop.
Weaken the invariant to `invariant isOutcome(outcome)`, and the verifier can no longer show that the contract holds both stakes after the loop:

```
Verification failed:
  when ALL participants are honest
  of theorem: assert
  msg: "balance sufficient for transfer"
  at ./index.verum:106:25:application

  // Violation Witness

  const UInt.max = 18446744073709551615;

  const wager/584 = "Alice".interact.wager;
  //    ^ could = 1
  //      from: ./index.verum:39:7:property binding
  const netBalance/632 = <loop variable>;
  //    ^ could = 0
  //      from: ./index.verum:72:22:while
...
Checked 109 theorems; 4 failures (and 2 omitted repeats) :'(
```

`netBalance` is the contract's balance inside the loop: without the invariant, it could be anything, here `0`.
With `balance() == 2 * wager` restored, the program checks 125 theorems, and the game is complete.

## What you have proved

For every possible run of this game, and with no specification beyond the program itself, the verifier has shown that:

+ every transfer is covered by the contract's balance, and the balance is zero when the game ends, so no stake is lost or left behind;
+ no arithmetic overflows, underflows or divides by zero;
+ Bob cannot know Alice's hand when he plays;
+ every `assert` holds, whether the participants are honest or not.

It has not shown that the frontends are honest, that the salt is random, or that the hash cannot be broken: those are assumptions.
The guide's section [What Verum refuses, and why](##guide-verum) lists what Verum rules out to keep these proofs meaningful.

## Next steps

+ [Verum](##guide-verum): the language guide, including data types, `match`, refinement types, races and views.
+ [Verum reference](##guide-verum-reference): every type, form and built-in function in one place.
+ [Frontends for Verum programs](##guide-verum-frontend): a JavaScript frontend for this game, and one that uses an API, a view and an event.
+ [Getting started](##guide-verified-solidity-start): emit verified Solidity and use the verification report in CI.
