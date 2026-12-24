# Feature: `reach-sol` Rust crate, a verified-or-absent compile API for Cargo

## Feature Description
`rust/reach-sol/` is a small Rust library that drives `reachc --sol` from Rust code or from a `build.rs` script.
It returns typed artifacts (Solidity source, ABI JSON, and a parsed verification report) **only** when verification succeeded.
A contract that fails verification, whether written in `.verum`, `.rsh` or `.rmo`, therefore fails `cargo build`.
The ABI can be passed to existing Rust Ethereum tooling (for example alloy's `sol!` macro); this repository does not write its own binding generator.
This is the Rust host binding.
The contract language itself is specified in `specs/verum-functional-language.md`.

## User Story
As a Rust developer integrating verified contracts into a Rust codebase
I want `cargo build` to compile and verify my contracts and give me typed artifacts
So that an unverified contract can never reach my Rust code or my deployment

## Problem Statement
From Rust there is no supported way to call the verifying compiler.
A Rust project today has to shell out to `scripts/reach-sol`, read its stdout, and trust that the files in `build/` came from the run that just finished.
It gets no typed report, and nothing guarantees the artifacts were verified or are current.

## Solution Statement
A library crate whose only runtime dependencies are `serde`, `serde_json` and `tempfile`.
For each call it does the following:
1. Runs `reachc --sol --disable-reporting -o <fresh temp dir> <src>`, the same flags as `scripts/reach-sol`.
2. Parses every `<root>.<app>.verify.json`.
   `hs/src/Reach/Compiler.hs` writes that file last and sets `vr_verified: true` only when every other artifact is complete.
3. Returns `Artifacts` only when every report is verified and every artifact is present.

A `build` module wraps this for `build.rs`.
It prints `cargo:rerun-if-changed`, copies results into `OUT_DIR` with each `verify.json` copied last, and fails the build with the counterexample text.

## Relevant Files
- `scripts/reach-sol`: the reference for the flags and for the `REACHC` override.
- `hs/src/Reach/Compiler.hs`: read only.
  `removeSolArtifacts` and the `finishArtifacts` comment establish that `verify.json` is the commit marker.
  The artifact root is `takeBaseName ccSource`.
- `examples/verified-solidity/build/index.main.verify.json`: the report schema (`vr_verified`, `vr_failed`, `vr_theoremCount`, `vr_app`, `vr_source`, `vr_failures`, `vr_modes`, `vr_verifyArithmetic`).
  Since 2026-12-24 it also has `vr_solver` and `vr_cache`; hit counts differ between runs, so compare reports by field and not byte for byte.
- `.github/workflows/ci.yml`: add the `rust` job.
- `AGENTS.md`, `manifest.yml`: register the `rust/` component and its commands, and add it to Risk Areas as High.

### New Files
- `rust/reach-sol/Cargo.toml`, `Cargo.lock`, `src/lib.rs`, `src/report.rs`, `src/build.rs`
- `rust/reach-sol/tests/fake_reachc.rs`, `tests/fixtures/`: tests that run against a stub compiler.
- `rust/reach-sol/tests/e2e.rs`: an end-to-end test against the real `reachc`, `#[ignore]` by default.
- `rust/examples/verified-cargo/`: an example package whose `build.rs` verifies a contract and whose binary prints the ABI function names.
  It includes `check-broken.sh`.

## Contract
**Risk**: R3.
If the crate returns artifacts that are stale or failed verification, a Rust caller deploys an unverified financial contract while believing it is verified.
The paths are unlisted (`rust/` is new), so the tier is set by consequence.
`AGENTS.md` must list `rust/reach-sol/` as High.

**Invariants**:
1. `Compiler::compile` returns `Ok` only when all of these hold:
   - the `reachc` exit status is 0;
   - at least one `<root>.<app>.verify.json` exists in a temp dir created for this call;
   - every such report parses, with `vr_verified == true` and `vr_failed == 0`;
   - each app's `.sol` and `.abi.json` exist in that same directory.
   Any other outcome is `Err`, and no artifact contents or paths reach the caller.
2. Stale artifacts in the user's `build/` or in `OUT_DIR` are never read.
   Results are copied to the destination only after invariant 1 holds, with `.sol` and `.abi.json` copied before `verify.json`.
3. The public API has no way to disable verification or arithmetic checks.
   The argv passed is exactly `--sol --disable-reporting -o <tmp> <src>`.
4. Library code never panics: no `unwrap`, `expect` or `panic!`.

**Refusals** (returned as `Err`):
- `ToolNotFound`
- `CompilerFailed { status, stderr }`
- `VerificationFailed { reports, stderr }`
- `MalformedReport`: a required field is missing or has the wrong type.
  Unknown extra fields are allowed.
- `MissingArtifact`
- `Timeout`: the child is killed and the temp dir dropped.

**Failure behaviour**:
- If the process crashes, is killed or times out mid-write, the temp dir holds no complete verified set.
  Invariant 1 turns that into `Err`, and the temp dir is removed when it is dropped.
- If copying to the destination fails half-way, `verify.json` (the commit marker) may be absent, and the helper returns `Err`.
- The default timeout is none, because a legitimate verification run can take 16 minutes or more.

**Simpler alternative rejected**:
- *Document shelling out to `scripts/reach-sol`.*
  It gives no typed result, and nothing protects against stale or unverified artifacts.
- *A proc macro.*
  It would run a long external process inside `rustc` and break incremental builds and rust-analyzer.
- *Our own ABI binding generator.*
  alloy's `sol!` already consumes ABI JSON.

## Implementation Plan
### Phase 1: Foundation
Create the crate, the `VerifyReport` types and the error type.
### Phase 2: Core Implementation
Write `Compiler::compile` with the invariants above, and the tests against the stub compiler.
### Phase 3: Integration
Add the `build` helper, the example package, CI, and the docs and agent configuration.

## Step by Step Tasks
IMPORTANT: Execute every step in order, top to bottom.

### 1. Create the crate and report types
- Run `cargo new --lib rust/reach-sol` (stable Rust, edition 2021).
  Then run `cargo add serde --features derive`, `cargo add serde_json` and `cargo add tempfile`.
  Commit `Cargo.lock`.
- In `src/report.rs`, define `VerifyReport` and `ModeResult` with `Deserialize`.
  Make the fields listed in Relevant Files required.
  Allow unknown fields.
  Give the Rust fields snake_case names with `#[serde(rename = ...)]`.

### 2. Implement `Compiler::compile`
- Define:
  - `Compiler::from_env()`, which reads `REACHC` and otherwise looks on `PATH`;
  - `Compiler::with_reachc(path)`;
  - `Compiler::with_timeout(Duration)`;
  - `compile(&self, src: &Path) -> Result<Vec<Artifacts>, Error>`;
  - `Artifacts { app, solidity_path, abi_path, report_path, abi: serde_json::Value, report: VerifyReport }`;
  - an `Error` that implements `Display` and `std::error::Error` by hand.
- Implement invariants 1–4.
  Collect stdout and stderr without deadlock, using separate reader threads or `wait_with_output`.
  Pass the source path as an `OsStr`, with no shell involved.

### 3. Test against a stub compiler
- Write per-test stub `reachc` scripts in temp dirs, passed in through `Compiler::with_reachc`, so the tests can run in parallel.
- Cover every case under Negative Cases.
- Add an `#[ignore]` end-to-end test that compiles `examples/verified-solidity/index.rsh` with the real `reachc`, and also a `.verum` example once the Verum spec has shipped.

### 4. Add the `build` helper and example package
- Add `reach_sol::build::compile_contracts(dir)`.
  It finds the sources in `dir` that are not libraries; a library is listed in an optional `reach-sol.toml` `libs = [...]`.
  It prints `rerun-if-changed`, compiles each source, copies the results into `OUT_DIR/reach-sol/` with each `verify.json` copied last, and returns the paths after every copy has succeeded.
- Add `compile_contracts_or_exit(dir)`, which prints `cargo:warning` lines with the counterexample and exits non-zero.
- Create `rust/examples/verified-cargo/`.
  Its `build.rs` calls the helper, and its `main.rs` uses `include_str!` on the ABI and prints the function names.
  The README shows the hand-off to alloy's `sol!`.
- `check-broken.sh` enables a contract that fails verification and requires `cargo build` to fail with the counterexample line in its output.

### 5. Wire up CI, docs and agent configuration
- Add a `rust` job to CI: `cargo fmt --check`, `cargo clippy --all-targets -- -D warnings`, `cargo test --locked`.
- Add a crate README and a short section in the getting-started guide, with one sentence per line.
- In `AGENTS.md` and `manifest.yml`, add the `rust/` component, its commands, and a High risk entry.
  Add a changelog entry.

### 6. Run the validation commands

## Testing Strategy
### Unit Tests
- Report deserialisation covers: success; failure; a missing required field; a wrong field type; an extra unknown field, which must be accepted.
- A pure mapping from (exit status, report) to `Result`, tested over status 0/1 × `vr_verified` true/false/missing × `vr_failed` 0/1.
  Only (0, true, 0) gives `Ok`.
### Integration Tests
- The stub-compiler suite.
- The real-compiler end-to-end test (`--ignored`).
- The example package: `cargo run` succeeds, and `check-broken.sh` shows the broken build fails.
### Negative Cases
- Inv. 1: exit status 0 with `vr_verified: false` gives `VerificationFailed`.
- Inv. 1: exit status 0 with no `verify.json` gives `MissingArtifact`.
- Inv. 1: a report missing `vr_verified` gives `MalformedReport`.
- Inv. 1: `vr_verified: true` with `vr_failed: 1` gives `VerificationFailed`.
- Inv. 1: two apps where one fails gives `Err`, with no `Artifacts` for the app that passed.
- Inv. 1: a missing `.abi.json` gives `MissingArtifact`.
- Inv. 2: valid-looking stale artifacts in `<src>/build/` and in `OUT_DIR`, with a stub that exits 1, gives `Err`, and the stale files are not returned.
- Inv. 2: a read-only destination for `verify.json` means the helper returns `Err`, and no `verify.json` sits at the destination.
- Inv. 3: the stub records its argv, and the test requires exactly `--sol --disable-reporting -o <tmp> <src>`.
- Timeout: a stub that sleeps 30 s, with a 1 s timeout, gives `Timeout`, and the stub's PID no longer exists afterwards.
- `REACHC=/nonexistent` gives `ToolNotFound`.
### Edge Cases
- Source paths containing spaces and non-ASCII characters.
- Very large stderr output.
- Several apps exported from one source.
- A `.verum`, `.rmo` or `.rsh` source, where the artifact root is the base name without its extension.

## Acceptance Criteria
1. `cd rust/reach-sol && cargo test --locked` passes, covering every negative case.
   `compile` returns `Ok` only for (status 0, verified, no failures, all artifacts present in a fresh dir).
   `cargo clippy --all-targets -- -D warnings` and `cargo fmt --check` are clean.
   This fails if any negative case gives `Ok` or panics.
2. In `rust/examples/verified-cargo`, `cargo run` prints the ABI function names, and `check-broken.sh` shows that `cargo build` fails with the counterexample line.
   This fails if a contract that fails verification builds.
3. CI runs the `rust` job and it passes.
   `AGENTS.md` and `manifest.yml` list `rust/reach-sol/` as High.
   The changelog has an entry.
   This fails if any is missing or red.

## Validation Commands
- `cd rust/reach-sol && cargo fmt --check && cargo clippy --all-targets -- -D warnings && cargo test --locked`
- `cd rust/reach-sol && REACHC="$(cd ../../hs && stack exec -- which reachc)" cargo test --locked -- --ignored`
- `cd rust/examples/verified-cargo && cargo run && ./check-broken.sh`

## Work Breakdown
**Complexity**: S.
- 6 steps.
- One new subsystem (`rust/`) plus CI and docs.
- No migration.
- About 8 new files.
These signals sit at the S/M boundary.
A tight scope keeps it at 2 tickets.

**Recommended tickets**: 2

**Project**: Verum language (shared with `specs/verum-functional-language.md`)

| # | Title | Type | Scope | Domain | Priority | Depends On | AC |
|---|---|---|---|---|---|---|---|
| 1 | Add the `reach-sol` crate with a verified-or-absent compile API | feature | Steps 1–3 and the `rust` CI job. Ships: a typed Rust API over `reachc --sol`. | rust | 2 | — | 1, 3 |
| 2 | Add the `build.rs` helper and the `verified-cargo` example | feature | Steps 4–6. Ships: `cargo build` verifies contracts. | rust | 3 | 1 | 2, 3 |

## Notes
- New dependencies, added with `cargo add`: `serde` (derive), `serde_json`, `tempfile`.
- The crate does not depend on Verum and can ship first, since it works on `.rsh` today.
- A future `reach! { ... }` proc macro would only `include!` artifacts produced by `build.rs`, keyed by a content hash, and would never run `reachc` inside `rustc`.
