'reach 0.1';

// A transfer in a local branch still updates the balance that later checks
// see: the second branch can overdraw after the first one paid out.
export const main = Reach.App(() => {
  setOptions({ connectors: [ETH] });
  const A = Participant('A', { xs: Array(UInt, 2) });
  init();
  A.only(() => { const xs = declassify(interact.xs); });
  A.publish(xs).pay(1);
  if (xs[0] > 5) { transfer(1).to(A); }
  if (xs[1] > 5) { transfer(1).to(A); }
  transfer(balance()).to(A);
  commit();
});
