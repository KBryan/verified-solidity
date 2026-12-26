'reach 0.1';

// On Ethereum the product of `muldiv` is not wide: `x * 2` wraps to 0 for
// x = 2^255. So the quotient is not `x`, and both must be refused.
// t/y/sol_only_muldiv_product.rsh bounds the product.
export const main = Reach.App(() => {
  setOptions({ connectors: [ETH] });
  const A = Participant('A', { x: UInt, show: Fun(true, Null) });
  init();
  A.only(() => { const x = declassify(interact.x); });
  A.publish(x);
  const q = muldiv(x, 2, 2);
  assert(q == x, "muldiv");
  const v = veriMuldiv(x, 3, 3);
  assert(v == x, "veriMuldiv");
  commit();
  A.interact.show([q, v]);
});
