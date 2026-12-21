'reach 0.1';
// Verum lowering target: a parameter refinement is an assert, proved at the
// call site; here the published value may be 0, so verification fails.
const f = (a$arg) => { const a = is(a$arg, Refine(UInt, (x) => x > 0)); return a; };
export const main = Reach.App(() => {
  setOptions({ verifyArithmetic: true });
  setOptions({ connectors: [ETH] });
  const A = Participant("A", { x: UInt });
  init();
  A.only(() => { const x = declassify(interact.x); });
  A.publish(x);
  const y = f(x);
  commit();
  exit();
});
