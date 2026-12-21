'reach 0.1';
// Verum lowering target: annotations become value-level `is`, a negative
// position, so a refinement on a parameter or a result is an assert.
const f = (a$arg) => { const a = is(a$arg, Refine(UInt, (x) => x > 0)); return is((a + 1), Refine(UInt, (r) => r > 1)); };
assert(f(1) == 2);
export const main = Reach.App(() => {
  setOptions({ verifyArithmetic: true });
  setOptions({ connectors: [ETH] });
  const A = Participant("A", { x: UInt });
  init();
  A.only(() => { const x = declassify(interact.x); });
  A.publish(x).check(() => { check((x > 0) && (x < 100)); });
  const y = f(x);
  assert(y > 1);
  commit();
  exit();
});
