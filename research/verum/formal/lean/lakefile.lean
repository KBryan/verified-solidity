import Lake
open Lake DSL

/-- The formal semantics of a core of Verum. It has no dependencies.
Nothing that compiles a Verum program uses it. -/
package «verum-formal» where
  leanOptions := #[⟨`autoImplicit, false⟩, ⟨`relaxedAutoImplicit, false⟩]
  moreLeanArgs := #["-DwarningAsError=true"]

@[default_target]
lean_lib Verum

/-- What reads the syntax tree of the production parser. -/
lean_lib Import

/-- Tests that run while they are compiled, and the audit of axioms. -/
@[default_target]
lean_lib Tests where
  globs := #[.submodules `Tests]

/-- What the principal theorems say, without their proofs, for `lake comparator`.
It is not built by default, and here a `sorry` is not an error. -/
lean_lib Statements where
  moreLeanArgs := #["-DwarningAsError=false"]

/-- The same, for the theorems about whole histories of a contract. -/
lean_lib StatementsProtocol where
  moreLeanArgs := #["-DwarningAsError=false"]

/-- Replays recorded traces of the Haskell reference interpreter. -/
@[default_target]
lean_exe «verum-fixtures» where
  root := `Fixtures
