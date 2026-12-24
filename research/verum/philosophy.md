# Design principles

A feature belongs in Verum if it makes contracts safer, simpler or more expressive, without making either of the others worse.
If it does none of these, it is left out.

1. **A claim is proved, checked when the contract runs, or refused.**
   Nothing is assumed silently.
   Verum has no `assume`, and a refinement that Reach would assume is an error.
2. **Safety that can be automatic has no switch.**
   Arithmetic is always verified, and verification cannot be turned off.
3. **"Not decided" means "no".**
   A solver that gives up has not proved anything.
4. **One way to write each thing, and one meaning for each name.**
   There is no shadowing, reassignment or recursion.
   This helps a reader, and helps an agent that has seen few examples.
5. **The protocol is visible.**
   A program reads in the order things happen: who publishes, who pays, who may be late.
   The compiler inserts only what follows from that structure.
6. **An error says where, what and why, in the program's own terms.**
   A person and a program get the same facts.
7. **Small enough to learn from one page of reference.**
   A new construct has to earn its place over a function or a pattern.
8. **Say what is not covered.**
   A tool that is trusted for more than it proves is dangerous.
   "Verified" always comes with what was verified.

## Where the principles pull against each other

- **Automatic safety against silence.**
  By principle 2 the compiler should do more on its own; by principle 5 it should not add behaviour the author cannot see.
  Verum adds proofs freely, and run-time behaviour only where the structure demands it.
- **Catching omissions against noise.**
  A program that forgot who may call an `api` used to verify.
  A warning would also fire on every `api` that is meant to be open, so an open one now says `by anyone`, and leaving `by` out is an error.
  See the [spec](../../specs/verum-api-callers.md).
- **Smallness against convenience.**
  Several patterns, such as `check(amount <= UInt.max - total)`, are repeated in almost every contract.
  They stay explicit because each can refuse a caller, which the author should see.
