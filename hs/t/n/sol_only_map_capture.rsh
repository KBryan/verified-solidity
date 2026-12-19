'reach 0.1';

// The invariant mentions the loop variable `cap`, which `lower` changes without
// touching the map. After put(5) and lower(0) it is false, so it must fail.
// t/y/sol_only_map_capture.rsh only raises `cap`, and verifies.
export const main = Reach.App(() => {
  setOptions({ connectors: [ETH] });
  const D = Participant('D', {});
  const U = API('U', {
    put: Fun([UInt], Null),
    lower: Fun([UInt], Null),
  });
  init();

  D.publish();
  const m = new Map(UInt);
  const [ cap ] = parallelReduce([ 1000 ])
    .invariant(balance() == 0)
    .invariant(m.all((s) => s <= cap), "all below cap")
    .while(true)
    .api_(U.put, (v) => {
      check(v <= cap, "v fits");
      return [ (k) => { m[this] = v; k(null); return [ cap ]; } ];
    })
    .api_(U.lower, (c) => {
      check(c <= cap, "only lower");
      return [ (k) => { k(null); return [ c ]; } ];
    });
  commit();
  exit();
});
