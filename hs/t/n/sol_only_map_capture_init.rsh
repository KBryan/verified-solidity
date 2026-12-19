'reach 0.1';

// The fold starts from the loop variable `cap`, which `lower` changes without
// touching the map, so the fold's value changes too and this must fail.
export const main = Reach.App(() => {
  setOptions({ connectors: [ETH] });
  const D = Participant('D', {});
  const U = API('U', {
    lower: Fun([UInt], Null),
  });
  init();

  D.publish();
  const m = new Map(UInt);
  const [ cap ] = parallelReduce([ 1000 ])
    .invariant(balance() == 0)
    .invariant(m.reduce(cap, (acc, _) => acc) == 1000, "fold is 1000")
    .while(true)
    .api_(U.lower, (c) => {
      check(c <= cap, "only lower");
      return [ (k) => { k(null); return [ c ]; } ];
    });
  commit();
  exit();
});
