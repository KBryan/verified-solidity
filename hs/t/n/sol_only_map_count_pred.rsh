'reach 0.1';

// Counting a Map makes no overflow claim of its own, but the arithmetic of the
// predicate still does
export const main = Reach.App(() => {
  setOptions({ connectors: [ETH] });
  const A = Participant('A', {});
  init();
  A.publish();
  const used = new Map(UInt);
  var ops = 0;
  invariant(balance() == 0 && used.count((x) => x + 1 > 0) <= UInt.max);
  while (ops < 100) {
    commit();
    A.publish();
    ops = ops + 1;
    continue;
  }
  commit();
  exit();
});
