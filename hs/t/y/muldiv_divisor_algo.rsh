'reach 0.1';

// The results are known without a product, which Algorand does not have for
// `UInt256`. The contract only checks that the divisors are not zero.
export const main = Reach.App(() => {
  setOptions({ connectors: [ALGO] });
  const A = Participant('A', { x: UInt, y: UInt, w: UInt256, show: Fun(true, Null) });
  init();
  A.only(() => {
    const [ x, y, w ] = declassify([ interact.x, interact.y, interact.w ]);
  });
  A.publish(x, y, w);
  const a = muldiv(x, y, x);
  const b = safeMuldiv(w, UInt256(y), w);
  assert(a == y, "a");
  assert(b == UInt256(y), "b");
  assert(x > 0 && w > UInt256(0), "the contract checked the divisors");
  commit();
  A.interact.show([ a, b ]);
});
