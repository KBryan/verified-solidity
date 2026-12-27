# `verum-hunt`: compare a deployed contract with a proved model

`scripts/verum-hunt.py` looks for bugs in a contract that is already deployed, in whatever language it was written.
You write what the contract should do as a Verum program, the *model*, and the compiler proves its claims.
The tool copies the contract to a local fork of its chain, makes the same random calls on both, and reports where they differ.

A difference is a **candidate**: the contract is wrong, or the model is, and a person decides which.
**Finding no difference is not proof that the contract is safe.**

This is the first version.
It handles one contract without a proxy, with ether and no tokens, whose state the model can start from.
It does not try reentrancy.

## Try it

[`10-multisig-treasury`](10-multisig-treasury) has an adapter for two treasuries with three owners.
In one of them an owner can approve their own payment.

```bash
scripts/check-verum-hunt.sh      # deploys both to a local chain, hunts, and tries what must be refused
```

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

Each call is a transaction of its own, from an account and not from a contract.
After it: whether it was accepted, the answer, the ether that each named account received, what each contract holds, and the views that the adapter names.
After a refused call, what it holds and the views must still agree.
If the adapter does not compare the answers of a function, the report names it.

At the end of each sequence, the target alone gets calls without data and to functions that it does not have, with and without ether.
If it accepts one that `functions` does not list, the result is `not-covered`.
A fallback that accepts only some selectors, or some callers, can go unnoticed.

It does not compare events, tokens, or an account that the adapter does not name, except through what the contract holds.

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
