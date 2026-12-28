# `verum-hunt`: compare a deployed contract with a proved model

`scripts/verum-hunt.py` looks for bugs in a contract that is already deployed, in whatever language it was written.
You write what the contract should do as a Verum program, the *model*, and the compiler proves its claims.
The tool copies the contract to a local fork of its chain, makes the same random calls on both, and reports where they differ.

A difference is a **candidate**: the contract is wrong, or the model is, and a person decides which.
**Finding no difference is not proof that the contract is safe.**

This is the first version.
The [guide](../../docs/src/guide/verum-hunt/index.md) has a first hunt, what the tool found and missed in tests, and what to do with a finding.
This page is the reference.
It handles one contract, or one proxy and what it runs, with ether and at most one ERC-20 token.

## Try it

[`10-multisig-treasury`](10-multisig-treasury) has an adapter for two treasuries with three owners.
In one of them an owner can approve their own payment.

[`reentrancy-vault`](reentrancy-vault) has an adapter for three vaults.
One can be emptied by an account that withdraws again while it is paid.
One leaves no gas for a second call, and one allows it and is correct.

[`live-vault`](live-vault) has an adapter for a vault that people already use: it runs behind a proxy, and holds tokens of others.
In one of the two, giving to oneself makes tokens out of nothing.

```bash
scripts/check-verum-hunt.sh      # deploys them to a local chain, hunts, and tries what must be refused
```

[Twelve more pairs](../../research/verum/evidence/hunt/README.md) show what the tool notices, and how many harmless differences had to be accepted.

## A hunt of your own

A hunt is a file such as [`good.json`](10-multisig-treasury/good.json), and an adapter such as [`Adapter.sol`](10-multisig-treasury/Adapter.sol).

```bash
export VERUM_HUNT_RPC_URL=...    # a secret; an old block needs an archive node
scripts/verum-hunt.py check hunt.json
scripts/verum-hunt.py run hunt.json ~/hunts/2026-12-27
scripts/verum-hunt.py replay ~/hunts/2026-12-27/case.json
```

| Field | Meaning |
|---|---|
| `target` | `chainId`, `address` and `block`. Never `latest`: a report is about one block. `evmVersion` is what the chain runs (default `osaka`) |
| `authority` | `kind` is `own`, `programme` (a published bug bounty or security policy), `historical` (an incident that is over and published) or `fixture` (local chain 31337). `programme` and `historical` need the `url` of the page |
| `disclosure` | whom to tell about a finding; required for `own` and `programme` |
| `model`, `adapter` | paths, from the hunt |
| `functions` | every function of the target, by signature or selector: `"compared"`, `"view"`, or `{ "ignored": "why" }`. `receive` is a call without data, and `fallback` a call to a function that the target does not have; each is required if the target accepts such a call |
| `accepted` | differences that are not bugs; see [below](#accept-a-difference) |
| `assumptions` | texts that the report repeats. `delegatecall` is required if the target can run another contract's code, and `selectors` if a listed function is not found in the bytecode |

`authority` is your statement.
The tool cannot check it.

**Write the model from what users are promised, not from the code.**
A model that copies the code copies its bugs, and then the two agree.

The adapter makes each call on both contracts; [`Hunt.sol`](Hunt.sol) says how.
An adapter is code that runs on your computer, so read one from somebody else before you run it.

### What it compares

Each call is a transaction of its own, whose sender is also its origin.
After it: whether it was accepted, the answer, the ether that each named account received, what each contract holds, and the views that the adapter names.
After a refused call, what it holds and the views must still agree.
If the adapter does not compare the answers of a function, the report names it.

At the end of each sequence, the target alone gets calls without data and to functions that it does not have, with and without ether.
If it accepts one that `functions` does not list, the result is `not-covered`.
A fallback that accepts only some selectors, or some callers, can go unnoticed.

It does not compare events, or an account that the adapter does not name, except through what the contract holds.

### A contract that is already in use

A deployed contract holds money of people whose accounts the model does not know.
So new accounts make the calls, and the model begins with what everybody else has in it, as **one number**.
[`live-vault/index.verum`](live-vault/index.verum) takes that number as `others`, and proves that nobody else can take it.
If the target and the model do not begin with the same amounts, the result is `cannot-attach`.

**One number does not say whose it is.**
If the target moves money from one earlier user to another, the sum stays right, and nothing differs.
So name some of them in `look`, with a view that must not change while they make no calls:

```solidity
unchanged(abi.encodeWithSignature("balanceOf(address)", somebody));
```

The report says what the target held, and how many views were watched like this.
It cannot see a loss of an earlier user whom you do not name.

### A token

```solidity
useToken(coin, rich, 100);                  // before deployModel, and after the actors
deployModel(a, 0, abi.encode(0, coin, others));
openModel(a, 0, others, data);              // if the model takes in the tokens in a second step
```

Each actor has 100 tokens before each call, taken on the fork from `rich`, an account that has enough at that block.
All actors let the target and the model take their tokens, so a mistake about allowances is not found.
What each actor has after a call is compared, and so is what the contract holds.

A token that takes a fee, rounds, or changes balances as time passes gives `cannot-attach`.
One that changes them only when somebody calls it, as some rebasing tokens do, is not noticed.

### A proxy

If the target is a proxy (EIP-1967 or EIP-1167), the functions of the contract that it runs must be listed too, along with the proxy's own.
The report has the address and the hash of both.
After an upgrade, the hash of the proxy is the same and the other is not, and `replay` refuses.

The tool finds the contract behind an EIP-1967 proxy in the slot where the standard puts it.
A proxy can run something else, so read its code.
Beacons and diamonds are not supported: they need `assumptions.delegatecall`.

### Reentering

An account that is paid can have code, and call the target again before the first call ends.
To try that, name such an account in `attach` with `reenterer`, and plan its call before `both`:

```solidity
reenter(r, 0, withdraw(), modelWithdraw(), false);
both(who, 0, withdraw(), modelWithdraw(), false);
```

If the target pays `r` during `both`, `r` makes the planned call from inside, once.
If the target accepts that call, the model gets it as well, *after* the first one.
So a contract that allows reentering and handles it correctly agrees with the model.
A difference, `reentering-differs`, means that reentering gave something that the same calls one after another do not.
It has its own kind, so an entry in `accepted` for the calls by themselves does not hide it.
`reentered()` tells the adapter, after `both`, whether that call was made and accepted by both.

- If the target refuses the call from inside, only the first call is compared.
- If the target accepts it and the model does not, everything that is compared must be as if it had not been made, and it must leave all storage as it was.
  Some contracts do nothing instead of refusing, and that is no difference.
  If it only stores something, the difference says `different-storage`: this may be harmless, such as a count of failed calls, or show much later.
  The report counts the calls that did nothing, and names their function under the answers that were not compared.
- If the target refuses the first call because of the one inside, nothing has happened, and the first call is compared without it.
- A payment with `transfer` or `send` leaves too little gas for a call, so none is made.
- The answer of a call that was reentered is not compared if both accept the call from inside, because it may be what is true after both.

The report says how often each of these happened, for each pair of functions.
**A pair that the target never accepted from inside may only mean that the adapter did not try it well.**
Only one call is made from inside, and only when ether is paid: not for tokens with hooks, not when a view of another contract is read in between, and not twice.

### Results

| Status | Exit | Meaning |
|---|---|---|
| `no-difference-found` | 0 | every `compared` function was accepted at least once, and nothing differed |
| `difference` | 1 | a call did something else on the target |
| `wrong-use` | 2 | the hunt is incomplete or refused |
| `model-rejected` | 3 | the compiler did not verify the model |
| `cannot-attach` | 3 | the model does not start like the target |
| `not-covered` | 3 | a compared function was never accepted, or the target accepts calls that are not listed |
| `not-repeated` | 3 | `replay` did not show the difference of the case |
| `infrastructure` | 3 | a tool or the RPC failed |

`OUT/report.json` has what was compared, what was not, and the differences.
It names the block and the hash of the code: after an upgrade it says nothing about the new code.
The list of functions comes from a search in the bytecode, which can miss some.

`OUT/case.json` has the first difference: one that needs no privileged account, if there is one, and then the shortest.
Others are in `case-2.json` and so on.
Each sequence is shortened until the difference no longer shows without any one of its steps.
A case is written also if the run fails after it found something, or takes more than an hour.
A failure can look like a difference, so `replay` it before you believe one.
A run that you stop leaves nothing.

A privileged account in the calls of a case may not be needed for it: another could perhaps do the same.
`after` in a call is how many blocks and seconds the adapter let pass before it.

`replay` makes the calls of a case again, and prints them.
It refuses if the code is not the same.
After you correct the model or the adapter, `replay` shows whether that explains the difference, but only a new `run` compares the rest.

### Accept a difference

A sequence stops at the first difference, so a harmless one can hide a bug.
If you know that one is harmless, say so:

```json
"accepted": [
  {
    "function": "approve(uint256,address,uint256)",
    "kind": "only-model-accepts",
    "when": "nothing is proposed",
    "reason": "the model accepts an approval from an owner, and changes nothing"
  }
]
```

The tool then undoes the call on both contracts, and goes on.
The report says how often that happened.

`when` is what the adapter said with `when(...)` before the call.
**Without it, the entry accepts the difference in every circumstance**, and would also hide, for example, an approval that is refused when it should not be.

`skip` in the adapter leaves out a call without making it.
The report counts these too.

## If you find something

1. Check the model first.
2. Do not try it on a public chain.
3. Tell the contact in `disclosure`, privately. Do not open a public issue.
4. Publish only after a fix.

The tool sends nothing to the chain: Foundry gets the address of a relay that passes on six methods, all of them reads.
`OUT` can be read only by you, and for a live contract it may not be in a git work tree.
The RPC provider can still see which contract is being read.
It is also trusted: if it gives false state, or false code each time, the comparison is about that.
Compare the hash of the code with another source.

## What it cannot find

Oracle manipulation, flash loans and other attacks across protocols; front-running; leaked secrets and weak randomness; stolen keys; anything in a function that is not compared; and anything that the model gets wrong in the same way.
Use it beside an audit, a bug bounty, limits on withdrawals and monitoring.
