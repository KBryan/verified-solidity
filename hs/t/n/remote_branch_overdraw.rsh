'reach 0.1';

// A remote call in a local branch still spends the balance: the second call
// may find nothing left to pay with.
export const main = Reach.App(() => {
  setOptions({ connectors: [ETH] });
  const A = Participant('A', { c: Contract, x: UInt });
  init();
  A.only(() => { const [c, x] = declassify([interact.c, interact.x]); });
  A.publish(c, x).pay(1);
  const r = remote(c, { f: Fun([UInt], UInt) });
  if (x > 5) { const y = r.f.pay(1)(x); void y; }
  if (x > 3) { const y = r.f.pay(1)(x); void y; }
  transfer(balance()).to(A);
  commit();
});
