'reach 0.1';

// A program for both networks must be right on each, so the product must fit
// in Ethereum's UInt, although Algorand has a wide one.
export const main = Reach.App(() => {
  setOptions({ connectors: [ETH, ALGO], verifyArithmetic: true });
  const A = Participant('A', { x: UInt, show: Fun(true, Null) });
  init();
  A.only(() => { const x = declassify(interact.x); });
  A.publish(x);
  enforce(x <= UInt.max, "the quotient fits");
  const q = muldiv(x, 3, 4);
  commit();
  A.interact.show(q);
});
