# Evidence: contracts compared with the reference interpreter

[Differential testing](../../assurance/differential-testing.md) explains the method and the results.

- `cases/`: short sequences of calls that every run repeats.
  Each showed a mistake that was planted in a scratch copy of the compiler or in its output; `why` says what it checks, and `foundWith` says which mistake.
  On the real compiler they all agree.
- `outside-assumptions/`: a sequence that cannot happen on a real chain, kept because of what it showed. It is not run.
- `runs/`: the reports of two complete runs.

```bash
scripts/check-verum-differential.sh --replay research/verum/evidence/differential/cases/08-escrow-timeout-late.json
```

To add a case, copy it from `cases/` in the output of a run, and add `why`.
It must agree once the mistake is corrected.
