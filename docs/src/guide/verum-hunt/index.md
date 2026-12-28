# {#guide-verum-hunt} Looking for bugs in deployed contracts

`scripts/verum-hunt.py` compares a contract that is already deployed, in whatever language it was written, with a Verum program that says what it should do.
It makes the same random calls on both, on a copy of the chain on your computer, and reports where they differ.

**Do not use it to decide that a contract is safe.**
In a test on contracts that others chose, it found 5 of 19 known mistakes.
It is an experiment, and one more way to look, beside an audit, a bug bounty, limits on withdrawals and monitoring.

## {#guide-verum-hunt-numbers} What it finds, and what it misses

There were three tests, each with rules and expected results that were written down first.
The author of the tool, an AI agent, also wrote the models, and no independent person has reviewed the results.

| Test | Mistakes found | False alarms on corrected contracts |
|---|---|---|
| Thirteen pairs of contracts, whose mistakes Verum is known to reject | 7 of the 7 that do harm and can be compared | 0 of 12 |
| 19 contracts from [SmartBugs Curated](https://github.com/smartbugs/smartbugs-curated), chosen and labelled by others | **5 of 19** | 3 of 8, and 1 of 8 after a correction |
| Six more of those contracts, all with reentrancy, to test that correction | 5 of 6 | 0 of 6 |

- **The first test favours the tool**: the mistakes were chosen because Verum rejects them.
  And in 10 of the 12 pairs that were compared, somebody first had to accept a harmless difference.
- **The second is the one to go by**, and by its own rule the result is little.
  The models forbid 8 of the 19 mistakes; it found 5 of these 8, and the rule asked for 6.
  Counted again with the corrected tool, the right name for one kind of difference, and a stricter rule, it is 7 of 19 with one choice of random calls and 6 of 19 with three others.
  That count was decided when the results were known.
- **In the third, the five that were found are nearly copies of one contract.**
  It says little about reentrancy in other designs.
  All six needed an accepted difference too, for between a quarter and a half of the calls.

In these tests it found:

- calls that should have been refused, such as an owner who approves their own payment, or anybody who can make themselves the owner;
- wrong arithmetic, payments and answers;
- a call to another contract that failed and was ignored;
- a second withdrawal from inside the first.

It missed or could not test:

- what the model allows too: front-running, a choice of block time, a bidder who refuses a refund;
- randomness that can be computed;
- calls whose data is malformed;
- reentering a contract that pays nothing;
- anything that the model has no function for.

The [results, with every miss](https://github.com/KBryan/verified-solidity/tree/main/research/verum/evidence/hunt), and the rules, are in the repository.

## {#guide-verum-hunt-first} A first hunt

The repository has two treasuries with three owners.
A payment needs two of them, but in `Bad.sol` the owner who proposes a payment can also approve it.
You need `reachc` 0.1.16 or later, `z3`, `solc` 0.8.26 or a later 0.8 on your `PATH`, and Foundry's `forge`, `cast` and `anvil`.

Start a local chain in one terminal, with no options, so that the addresses are those in the example:

```cmd
$ anvil
```

In another, at the root of the repository, deploy `Bad.sol`, with a key that Anvil publishes for tests:

```cmd
$ mkdir -p /tmp/first/src
$ cp research/verum/evidence/solidity-tools/contracts/10-multisig-treasury/*.sol /tmp/first/src
$ forge create src/Bad.sol:BadMultisig --root /tmp/first --broadcast \
    --rpc-url http://127.0.0.1:8545 \
    --private-key 0xac0974bec39a17e36ba4a6b4d238ff944bacb478cbed5efcae784d7bf4f2ff80 \
    --constructor-args 0x00000000000000000000000000000000000A11cE \
      0x0000000000000000000000000000000000000B0b 0x00000000000000000000000000000000000cA401
$ cast rpc anvil_mine
```

The hunt is about block 2, which the last command makes.
Now look for the mistake:

```cmd
$ export VERUM_HUNT_RPC_URL=http://127.0.0.1:8545
$ scripts/verum-hunt.py check examples/verum-hunt/10-multisig-treasury/bad.json
$ scripts/verum-hunt.py run examples/verum-hunt/10-multisig-treasury/bad.json /tmp/first/result
```

`run` first compiles the model, and stops if its claims are not proved.
Then it says, among other things:

```
- approve(uint256,address,uint256): only-target-accepts, in 169 sequences; the shortest found has 2 calls and a privileged account made some of them, which may not be needed
Each is a candidate: the target is wrong, or the model is. Check the model first.
```

This shows the two calls: one owner proposes a payment, and the same owner approves it.

```cmd
$ scripts/verum-hunt.py replay /tmp/first/result/case.json
```

## {#guide-verum-hunt-model} Write the model from what users are promised

**A model that copies the code copies its mistakes, and then the two agree.**
In the test with 19 contracts, all four contracts whose model has the same weakness were missed.

So write down first, without looking at the code, what the documentation, the interface and the published rules promise:

- who may make each call;
- what each call pays, and to whom;
- what must never happen, such as paying out more than somebody put in.

Then write that as a Verum program, with an `invariant` or `assert` for each thing that must never happen.
The compiler proves these, so the model cannot break them.
Whether you chose the right ones is not proved; see @{seclink("guide-verum-guarantees")}.

The model does not have to do everything that the contract does.
But the tool must be told about every function, and a function that the model does not have is not compared.
Give a reason for each, and read the list again at the end.
A `view` is compared only if the adapter names it in `look`, so name every one that shows who has what:

```json
"functions": {
  "deposit()": "compared",
  "count()": "view",
  "setLog(address)": { "ignored": "of the owner: another log" }
}
```

You also write an *adapter* in Solidity, which chooses the calls and says how each is made on the contract and on the model.
A bug that needs a call the adapter does not make is not found.
The [reference](https://github.com/KBryan/verified-solidity/blob/main/examples/verum-hunt/README.md) describes it, and the rest of `hunt.json`, with contracts that are already in use, tokens, proxies and reentrancy.

## {#guide-verum-hunt-read} Read a difference

**A difference is a candidate, not a bug.**
Look for the cause in this order:

1. The adapter: does it make the same call on both, with the same amounts?
1. The model: does it promise something that nobody else promised?
1. The contract.

| Kind | What happened |
|---|---|
| `only-target-accepts` | the contract accepts what the model refuses |
| `only-model-accepts` | the contract refuses what the model accepts; money may be locked |
| `paid-differently`, `holds-differently` | an account received, or the contract kept, another amount |
| `different-answer`, `different-view` | another answer to the call, or to a question after it |
| `reentering-differs` | a call from inside a payment gave something that the same calls one after another do not |

If a difference is harmless, you can accept it in `hunt.json`, with a reason.
**This can hide a bug**, because what the contract pays in an accepted call is not compared.
In one of the pairs, an accepted difference hid that a payment went to nobody, and the mistake was found only because another account made the same call.
So accept it only in the circumstance where you know why it happens.

If nothing differs, the result is `no-difference-found`.
It means that these random calls, on this code, at this block, showed nothing.
Read what the report lists as not compared.

## {#guide-verum-hunt-limits} What it cannot find

- Manipulated price oracles, flash loans, and other attacks across several protocols.
- Front-running, and other advantages from the order of transactions.
- Leaked secrets, and randomness that others can predict.
- Stolen keys, and an owner who abuses what they may do.
- Anything that the model gets wrong in the same way.
- Anything in a function, an account, a token or an event that is not compared.
  At most one ERC-20 token is; one that charges a fee is refused, and a mistake about allowances is not seen.
- **A loss of somebody who used the contract before**, unless you name them.
  The model has what everybody else holds as one number, so money that moves between two of them changes nothing.
- **A change that nothing compared shows**, until a later call shows it.
  The tool looks at what is stored only after a call from inside a payment that the model refuses.
- **A back door.**
  The functions are found by a search in the bytecode, which can miss some, and a function for unknown calls is tried only with random ones.
  In a test, a treasury that paid everything to one secret call gave `no-difference-found`.
  So read the code of a contract whose author you do not trust.
- Reentering without a payment in ether, or more than once in a call.
- Bugs that need many steps in the right order.
  By default it tries 500 sequences of 16 random calls.
- Code that was put there later.
  The report has the hash of the code that was compared, also of the contract behind a proxy.

## {#guide-verum-hunt-report} Before you start, and if you find something

Hunt only in your own contracts, or in those with a published bug bounty or security policy, and follow its rules.
An attack that is over and published can be studied too, at a block before it.
`hunt.json` must say which it is, but the tool cannot check that.

The tool sends no transaction: it gives Foundry the address of a relay that passes on six methods, all of them reads.
The RPC provider can still see which contract you read.
Its URL is a secret, so set `VERUM_HUNT_RPC_URL` in your environment, and put it in no file.
Your shell may keep what you type in one; `read -rs VERUM_HUNT_RPC_URL && export VERUM_HUNT_RPC_URL` asks for it instead.
An adapter is code that runs on your computer: read one from somebody else before you run it.

If you find something:

1. Repeat it with `replay`, and check the model and the adapter.
1. **Do not try it on a public chain**, also not with a small amount: others watch, and can copy it.
1. Tell the contact that the project names for this, privately.
   Do not open a public issue or pull request, and do not post it.
1. Send the calls of `case.json`, the block, and the hash of the code.
   Do not send the file as it is, because it has a path of your computer.
1. Publish only after it is corrected, and agree on when with the project.
