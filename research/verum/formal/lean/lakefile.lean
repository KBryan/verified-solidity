import Lake
open Lake DSL

/-- The formal semantics of a core of Verum. It has no dependencies.
Nothing that compiles a Verum program uses it. -/
package «verum-formal» where
  leanOptions := #[⟨`autoImplicit, false⟩, ⟨`relaxedAutoImplicit, false⟩]
  moreLeanArgs := #["-DwarningAsError=true"]

@[default_target]
lean_lib Verum

/-- Tests that run while they are compiled, and the audit of axioms. -/
@[default_target]
lean_lib Tests where
  globs := #[.submodules `Tests]

/-- Replays recorded traces of the Haskell reference interpreter. -/
@[default_target]
lean_exe «verum-fixtures» where
  root := `Fixtures
