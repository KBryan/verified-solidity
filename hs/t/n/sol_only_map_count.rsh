'reach 0.1';

// What must still fail when counting a Map makes no overflow claim of its own
export const main = Reach.App(() => {
  setOptions({ connectors: [ETH] });
  const A = Participant('A', { ready: Fun([], Null) });
  const U = API('U', { use: Fun([UInt], Null) });
  init();
  A.publish();
  const used = new Map(UInt, UInt);
  A.interact.ready();
  const [ ops ] = parallelReduce([ 0 ])
    .invariant(balance() == 0)
    // The program forgets to write to the map
    .invariant(used.size() == ops, "one entry for each operation")
    .while(true)
    .api_(U.use, (leaf) => {
      check(isNone(used[leaf]), "unused");
      return [ 0, (k) => {
        k(null);
        // Nothing bounds this
        return [ ops + 1 ];
      } ];
    });
  commit();
  exit();
});
