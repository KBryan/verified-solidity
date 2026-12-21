'reach 0.1';
// Verum lowering target: a result refinement is an assert on the returned
// value, never an assume; returning 5 for `r > 10` fails verification.
const g = (a$arg) => { const a = is(a$arg, UInt); return is(5, Refine(UInt, (r) => r > 10)); };
export const main = Reach.App(() => {
  setOptions({ verifyArithmetic: true });
  setOptions({ connectors: [ETH] });
  const A = Participant("A", { x: UInt });
  init();
  A.only(() => { const x = declassify(interact.x); });
  A.publish(x);
  const y = g(x);
  commit();
  exit();
});
