# A formal semantics of Verum

This directory gives a small core of Verum a mathematical meaning, in Lean 4, and proves things about it.
It is research.
The compiler does not use it, and nobody who writes a contract needs Lean.

**The production compiler is not formally verified.**
The theorems are about a model of the language, a model of two contracts, and a small compiler that exists for this purpose.

| Document | Answers |
|---|---|
| [Verum Core](../../../specs/verum-core-semantics.md) | What is the semantics, and how does it relate to the compiler? |
| [proof-matrix.md](proof-matrix.md) | What is proved, what is tested, what is assumed? Of the model, and of `verumc` |
| [trusted-computing-base.md](trusted-computing-base.md) | What must be right for this to mean anything? |
| [production-correspondence.md](production-correspondence.md) | What connects the model to `verumc`, and how strong is it? |
| [open-obligations.md](open-obligations.md) | What is not proved, and what would it take? |
| [lean/](lean/README.md) | How is it built, checked and extended? |

## What it establishes

1. The meaning of an expression is unique, and the evaluator computes it.
2. An expression with a type gives a value of that type, or one of five classified failures. It is never stuck.
3. A compiler from the core to a stack machine preserves values and failures.
4. If no obligation can fail, the code without tests does the same as the code with them. This is the argument on which `verumc --sol` rests when it emits `unchecked` arithmetic, made for a small language.
5. In a model of the merchant treasury, the contract holds what the treasury says, in every state that can be reached.
6. In a model of the coordination example, only a job that both workers accepted is executed, and nothing follows its end.
7. A function that the production parser read, and that passes two tests, has one result for all arguments, and its code in the research compiler gives it.
8. In both models, over any list of calls from the start, with refused ones among them: the treasury has paid out only to the merchant, and what is left is the rest; the reward leaves once, and only at the end.

## How to reproduce it

Install [elan](https://github.com/leanprover/elan), which installs the pinned Lean.

```bash
cd research/verum/formal/lean && lake build   # proofs, tests and the audit of axioms
scripts/check-verum-lean.sh                   # that, a second check by the kernel, and the fixtures
scripts/check-verum-lean.sh --independent     # and a checker that shares no code with Lean's
```

## How it relates to other evidence

Each kind of evidence covers what another leaves out.

| Evidence | About | Says |
|---|---|---|
| Z3, in each compile | one program, as Reach's intermediate program | its claims hold, for all inputs |
| Lean, here | the model of the language, and two models of programs | theorems, for all expressions or states |
| [Reference interpreter](../assurance/README.md) | the compiler and the emitted Solidity | agreement on the calls that were tried |
| [Fixtures](lean/README.md#fixtures) | this model and the interpreter, on functions as the production parser read them | agreement on the cases that were recorded |
| The same fixtures, on `verumc` | the verifier and the emitted contract | no false claim among them is proved, and the contract agrees on the calls |

It is milestone 8 of the [assurance programme](../../../specs/verum-compiler-assurance.md).
