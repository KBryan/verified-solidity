"reach 0.1";

// `veriAdd` proves its range in every program, not only under `--sol`.
// The assertion is false if the sum would overflow.
// t/y/branch_range_veri.rsh claims only what is true.
export const main = Reach.App(() => {
  const A = Participant("A", { x: UInt, y: UInt, see: Fun([UInt], Null) });
  init();
  A.only(() => { const [x, y] = declassify([interact.x, interact.y]); });
  A.publish(x, y);
  check(x <= UInt.max && y <= UInt.max);
  const sum = x <= UInt.max - y ? veriAdd(x, y) : UInt.max;
  assert(x <= UInt.max - y, "the sum never overflows");
  commit();
  A.interact.see(sum);
});
