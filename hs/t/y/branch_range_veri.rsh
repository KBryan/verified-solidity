"reach 0.1";

// t/n/branch_range_veri.rsh claims that the sum never overflows, which is false.
export const main = Reach.App(() => {
  const A = Participant("A", { x: UInt, y: UInt, see: Fun([UInt], Null) });
  init();
  A.only(() => { const [x, y] = declassify([interact.x, interact.y]); });
  A.publish(x, y);
  check(x <= UInt.max && y <= UInt.max);
  const sum = x <= UInt.max - y ? veriAdd(x, y) : UInt.max;
  assert(sum >= x && sum >= y, "at least both");
  commit();
  A.interact.see(sum);
});
