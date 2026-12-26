'reach 0.1';

// Algorand's `muldiv` has a wide product. Here it can be more than UInt.max,
// and only the quotient must fit. For Ethereum too, this is refused: see
// t/n/muldiv_product_both.rsh.
export const main = Reach.App(() => {
  setOptions({ connectors: [ALGO], verifyArithmetic: true });
  const A = Participant('A', { x: UInt, y: UInt, z: UInt, show: Fun(true, Null) });
  init();
  A.only(() => {
    const [ x, y, z ] = declassify([ interact.x, interact.y, interact.z ]);
    assume(z > 0);
    verifyMuldiv(x, y, z);
  });
  A.publish(x, y, z);
  require(z > 0);
  verifyMuldiv(x, y, z);
  const r = muldiv(x, y, z);
  enforce(x <= UInt.max);
  const q = muldiv(x, 3, 4);
  assert(q <= x, "at most x");
  commit();
  A.interact.show([r, q]);
});
