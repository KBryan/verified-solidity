'reach 0.1';

// t/n/sol_only_muldiv_product.rsh has no bounds, and is refused.
export const main = Reach.App(() => {
  setOptions({ connectors: [ETH] });
  const A = Participant('A', { x: UInt, y: UInt, z: UInt, show: Fun(true, Null) });
  init();
  A.only(() => {
    const [ x, y, z ] = declassify([ interact.x, interact.y, interact.z ]);
    assume(z > 0);
    verifyMuldiv(x, y, z);
  });
  A.publish(x, y, z);

  // `safeMuldiv` needs no bound: the contract checks the product.
  const s = safeMuldiv(x, 5, 5);

  // `verifyMuldiv` in a consensus step is a `require`, so it is a bound that
  // the contract checks.
  require(z > 0);
  verifyMuldiv(x, y, z);
  const r = muldiv(x, y, z);
  assert(y == 0 || x <= UInt.max / y, "the contract checked the product");

  enforce(x <= UInt.max / 3, "the product fits");
  const q = muldiv(x, 3, 3);
  assert(q == x, "muldiv");
  const v = veriMuldiv(x, 2, 2);
  assert(v == x, "veriMuldiv");
  const c = muldiv(6, 7, 2);
  assert(c == 21, "constants");
  commit();
  A.interact.show([s, r, q, v, c]);
});
