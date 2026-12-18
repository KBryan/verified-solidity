'reach 0.1';

// A call kept in place still sets its result where it returns: it may be 0.
export const main = Reach.App(() => {
  setOptions({ connectors: [ETH] });
  const A = Participant('A', { x: UInt });
  init();
  A.only(() => { const x = declassify(interact.x); });
  A.publish(x).pay(1);
  const f = () => {
    if (x > 5) {
      transfer(1).to(A);
      return 1;
    } else {
      return 0;
    }
  };
  const a = f();
  assert(a == 1);
  transfer(balance()).to(A);
  commit();
});
