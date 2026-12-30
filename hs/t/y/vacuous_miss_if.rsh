'reach 0.1';
// expect: no warning
// A known limit: if `x` is above 9 the step always fails, so the `assert` was
// proved about nothing. But the verifier reads an `if` without a publication
// in it as "if so, then", and all of that together can be true.
export const main = Reach.App(() => {
  setOptions({ connectors: [ETH] });
  const A = Participant('A', { x: UInt });
  init();
  A.only(() => { const x = declassify(interact.x); });
  A.publish(x);
  if (x > 9) {
    enforce(x < 5, "never");
    assert(x == 1000);
  }
  commit();
});
