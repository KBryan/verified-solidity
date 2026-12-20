# cross-check

An optional check that the builds of `../index.rsh` behave the same.
It is not part of CI.

| Target | Build |
|---|---|
| `evm` | The verified Solidity from `reachc --sol`, on Anvil. This is the reference. |
| `reach-algo` | The TEAL from Reach's ALGO connector. |
| `puya-arc4`, `puya-evm` | The same verified Solidity, compiled to TEAL by [puya-sol](https://github.com/algorandfoundation/puya-sol) in each of its ABI profiles. |

Each target runs 12 deposit and withdrawal scenarios, including wrong amounts, wrong times, the wrong caller, and unexpected payments.

## Run

```sh
./run.sh
```

It needs Docker, `git`, `uv`, `curl`, `solc`, `z3`, Foundry's `anvil`, and a built `reachc`.
It uses `$REACHC`, then `reachc` on `PATH`, then the newest build under `hs/.stack-work`.

The first run clones and builds puya-sol, including solc's libraries, so it is slow and needs about 6 GB of disk.
Later runs reuse that build.
Reach's TEAL is assembled with the `goal` from Reach's devnet image, because `reachc` cannot read the source maps that `goal` 5.1.2 writes.
The networks are private, listen only on loopback, and are removed at the end.

- `CROSS_CHECK_DIR` is where the checkout and logs go; the default is `~/.cache/verified-solidity/cross-check`.
  On macOS, do not put it under `~/Documents`, which Docker Desktop may not be able to read.
- `CROSS_CHECK_JOBS` is the number of compile jobs; the default depends on Docker's memory.

To free the space, delete that directory, the `reach-cross-check-build-*` Docker volumes, and the `reach-cross-check:toolchain` image.

## Results

The exit status is 0 only if every target agrees with the Solidity, apart from the differences listed in `KNOWN` in `crosscheck.py`.
Those must occur exactly as listed, so a change that removes one also fails until the list is updated.
puya-sol builds must refuse with the same `ReachError` number as the Solidity.
The ALGO connector's TEAL gives no error number, so it must only refuse.
A failure that is not the contract's decision, such as a missing resource, is reported as a failure and never as a refusal.

The known differences are both in the ALGO connector, and concern payments that the program does not expect:

- It accepts a payment sent with a publication whose pay amount is statically zero.
- It sends leftover funds to the deployer when the application ends, where the Solidity keeps them.

## What it does not show

- Agreement is evidence about these scenarios in this one small program, which uses no non-network tokens.
  It is not a proof, and Reach's verification does not extend to puya-sol's output.
- puya-sol is pre-release and unaudited; `run.sh` pins the commit that was checked.
- puya-sol's output refuses an unexpected payment only when it comes right before the call in the group.
  In any other position the payment is accepted, and it stays in the application.

puya-sol is licensed under the GPL, version 3 or later.
`run.sh` downloads it, and nothing from it is included here.
