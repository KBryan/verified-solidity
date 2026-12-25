# {#guide-verum-frontend} Frontends for Verum programs

A Verum program is the contract.
A *frontend* is the program each participant runs: it supplies the values and functions of the participant's interact interface, sends its transactions, and shows what happens.
`{!cmd} reachc` compiles a `.verum` file to the same JavaScript backend as a Reach program, `build/index.main.mjs`, so a frontend is written in JavaScript against Reach's standard library, `@reach-sh/stdlib`, exactly as for Reach.
This page shows two complete frontends, both run on a local devnet, and how each Verum form appears in JavaScript.
The [JavaScript frontend reference](##ref-frontends-js) documents every function used here.

## Running a frontend

With the compiler built from source (see [Getting started](##guide-verified-solidity-start-source); a release does not have `{!cmd} reach`) and Docker running, copy the example out of the repository and run it there:

```cmd
$ cp -r examples/rps-5-loop-verum ~/rps && cd ~/rps
$ REACH_DOCKER=0 REACH_CONNECTOR_MODE=ETH-devnet /path/to/verified-solidity/reach run
```

[`{!cmd} reach run`](##ref-usage-run) verifies and compiles `index.verum`, starts a devnet, and runs `index.mjs` in a container.
If verification fails, it stops there.
`REACH_DOCKER=0` selects the compiler you built: the published Docker images are older than Verum.
`{!cmd} reach down` stops the devnet.

To run the frontend with your own copy of Node.js instead, do the steps yourself:

```cmd
$ REACH_DOCKER=0 /path/to/verified-solidity/reach compile index.verum
$ docker run -d --rm --name devnet -p 8545:8545 reachsh/devnet-eth:0.1.13
$ npm install @reach-sh/stdlib@0.1.13-rc.3
$ ETH_NODE_URI=http://localhost:8545 REACH_CONNECTOR_MODE=ETH-devnet node index.mjs
```

+ `{!cmd} reach compile` verifies the program and writes the backend to `build/`.
  If verification fails, nothing is written.
+ `{!cmd} docker run` starts Reach's Ethereum devnet.
  `stdlib.newTestAccount` funds accounts from its faucet, so the examples here work only on a devnet.
+ `{!cmd} npm install` installs the standard library: the last release candidate of the original Reach, `0.1.13`.
+ `ETH-devnet` tells the standard library that the network is a devnet, whose clock it may advance (below); plain `ETH` does not.

## A participant's frontend

The last stage of the [tutorial](##tut-verum), `examples/rps-5-loop-verum`, has two participants, `Alice` and `Bob`.
Its frontend, `examples/rps-5-loop-verum/index.mjs`, plays one game:

```
load: /examples/rps-5-loop-verum/index.mjs
md5: 6a3666262e2e3e39c4cdf077025e41ed
```

+ Lines 2–4 load the standard library and the backend `{!cmd} reachc` wrote.
+ Lines 6–7 make two funded accounts on the devnet.
+ Line 13 gives Alice's account a handle on a new contract, which her first publish deploys.
  Line 14: Bob's account attaches to it, with `ctcAlice.getInfo()`, which resolves once it is deployed.
+ Lines 17–18: `makeEnum(3)` numbers its values `0`, `1`, `2` in the order they are declared, so the frontend names them by position.
+ Lines 21–34 implement `interface Player`.
  `..hasRandom` in the interface is `...stdlib.hasRandom` here: the source of randomness `makeCommitment` uses for the salt.
  A field of type `() -> ()` is a function that returns nothing.
+ Lines 36–50 run both participants at once.
  `ctcAlice.p.Alice(interact)` runs the participant `Alice` with the object `interact`, and settles when the program ends.
  Alice's object adds `wager` and `deadline`, Bob's adds `acceptWager`.
+ Lines 44–48: Bob's frontend is shown the wager and the deadline before he pays.
  Throwing an error stops Bob before he pays: this is how an honest frontend refuses terms it does not accept.
  Here it would also reject `Promise.all` and end the script, including Alice's side, so her wager would stay in the contract: outside a demonstration, run each participant as a program of its own.
  If Alice's frontend is still running, it keeps waiting: after `deadline` blocks, `closeTo` lets her publish, take back her wager, and see `informTimeout`.
  A devnet makes a block only when a transaction arrives, so a frontend that tests this must advance the clock itself, with `await stdlib.waitUntilTime(t)`.

Its output, from one run in which the first round was a draw:

```
Bob accepts the wager of 5 with a deadline of 10 blocks
Alice played Scissors
Bob played Scissors
Alice played Scissors
Bob played Paper
Alice saw: Alice wins
Bob saw: Alice wins
Alice went from 100 to 104.9953
Bob went from 100 to 94.9994
```

The differences from 105 and 95 are the gas each player paid.

## APIs, views and events

`examples/verum/07-merchant-shop` is a shop: a `Merchant` participant, an `api Customer by anyone { buy: (UInt) -> UInt }`, a `view Shop` and an `events Log`.
Its frontend, `examples/verum/07-merchant-shop/index.mjs`, has the merchant open the shop and a customer use it:

```
load: /examples/verum/07-merchant-shop/index.mjs
md5: 25359b2f5ff939b7647d86183d502fdf
```

+ Lines 13–17: the merchant runs `Merchant` and keeps the promise, which settles when the program ends: when the stock is sold.
+ Lines 20–22: the customer attaches, and takes the API `ctcCustomer.a.Customer` and the view `ctcCustomer.v.Shop`.
+ Lines 25–28: reading a view returns `['Some', value]`, or `['None', null]` before the program sets it and after the program ends.
+ Line 33 calls `buy`.
  The call pays what the `call`'s `paying` clause asks for, `quantity * price`, and returns the value passed to its `as` name: `receipt(left - quantity)` returns the stock left.
+ Lines 38–42: `buy(5)` asks for more than is left.
  The customer's frontend runs the `call`'s `allowing` rule and `checking` block first, so the call is refused before any transaction is sent, and costs nothing.
  The contract runs the same checks, so a caller with another frontend is refused on chain.
+ Lines 45–46 read the first `sold` event: an event stream starts at the contract's first event, so it sees the purchase made before it was opened.
+ Lines 48–49 buy the last item, which ends the program, and wait for the merchant's promise.

Its output:

```
Stock: 3
Bought 2; 1 left
Stock: 1
Refused: Customer.buy errored with Error: Assertion failed: Customer_buy: not enough stock
Event: 0x0596Cf51Cade07504D6f0db7d50ccca2e4bd1717 bought 2
Sold out. The merchant has 102.9988
```

The refusal names the failed `check`; the error's next lines give its line in `index.verum`.

## Verum values in JavaScript

| Verum | JavaScript |
|---|---|
| `UInt`, `UInt256` | A `BigNumber` when it comes from the contract; a number or a `BigNumber` when a frontend supplies it. `stdlib.parseCurrency(5)` is 5 of the network token (5 ETH on Ethereum), expressed in its smallest unit (wei). |
| `Bool` | `true` or `false`. |
| `Bytes(n)` | A string. |
| `Address` | An address string, or an account where an address is expected. `stdlib.formatAddress` prints one. |
| `()` | `undefined`: a function of type `(T) -> ()` returns nothing. |
| `(a, b)`, `{ f: a }` | An array, an object. |
| `Maybe(T)`, data types | `['Some', v]`, `['None', null]`: the constructor's name and its value. |
| A `makeEnum` value | A `UInt`, numbered from `0`. |

## What a frontend is trusted with

The verifier proves the contract's properties for every frontend, honest or not: a frontend cannot make the contract break an `invariant`, overspend its balance, or skip an `allowing` rule or a `checking` block.
It can still harm the program in three ways.
It can lie about its own participant: a `check` in an `at` block is a promise of the honest frontend, which the contract does not enforce.
It can stop responding: only a `within` deadline lets the others recover their money.
And anyone can call an API, such as `Customer.buy`, with any frontend or none: the contract refuses only the callers that the `api`'s `by` excludes.
The page [What Verum guarantees](##guide-verum-guarantees) lists which properties are proved and which are assumed.
