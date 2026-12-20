'reach 0.1';

// The invariants mention the loop variable `cap`, which `raise` changes without
// touching the map. Raising it keeps the first true, and cannot affect the second.
// t/n/sol_only_map_capture.rsh lowers it instead, and must fail.
export const main = Reach.App(() => {
  setOptions({ connectors: [ETH] });
  const D = Participant('D', {});
  const U = API('U', {
    put: Fun([UInt], Null),
    raise: Fun([UInt], Null),
    remove: Fun([], Null),
  });
  init();

  D.publish();
  const m = new Map(UInt);
  const [ cap ] = parallelReduce([ 1000 ])
    .invariant(balance() == 0)
    .invariant(m.all((s) => s <= cap), "all below cap")
    .invariant(m.all((s) => s > 0), "all positive")
    .while(true)
    .api_(U.put, (v) => {
      check(v > 0 && v <= cap, "v fits");
      return [ (k) => { m[this] = v; k(null); return [ cap ]; } ];
    })
    .api_(U.raise, (c) => {
      check(c >= cap, "only raise");
      return [ (k) => { k(null); return [ c ]; } ];
    })
    .api_(U.remove, () => {
      return [ (k) => { delete m[this]; k(null); return [ cap ]; } ];
    });
  commit();
  exit();
});
