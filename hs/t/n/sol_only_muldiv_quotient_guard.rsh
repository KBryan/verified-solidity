'reach 0.1';

// That the quotient fits says nothing about the product: `x <= UInt.max`
// always holds, and `x * 2` can still wrap.
export const main = Reach.App(() => {
  setOptions({ connectors: [ETH] });
  const A = Participant('A', { x: UInt, show: Fun(true, Null) });
  init();
  A.only(() => { const x = declassify(interact.x); });
  A.publish(x);
  enforce(x <= UInt.max, "the quotient fits");
  const q = muldiv(x, 2, 2);
  assert(q == x, "muldiv");
  commit();
  A.interact.show(q);
});
