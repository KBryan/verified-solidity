'reach 0.1';

// `size` and `count` of a Map, under `--sol`: issue #11. Without a claim about
// the size, a program that forgets to write to the map would verify; see the
// test of this name in `n`.
export const main = Reach.App(() => {
  setOptions({ connectors: [ETH] });
  const A = Participant('A', { ready: Fun([], Null) });
  const U = API('U', { use: Fun([UInt, Bool], Null), drop: Fun([UInt], Null) });
  init();
  A.publish();
  const used = new Map(UInt, Bool);
  A.interact.ready();
  const [ ops, yes ] = parallelReduce([ 0, 0 ])
    .invariant(balance() == 0)
    .invariant(used.size() == ops, "one entry for each operation")
    .invariant(Map.size(used) == ops && Foldable.size(used) == ops, "size")
    .invariant(used.count((b) => b) == yes, "count")
    .invariant(Map.count(used, (b) => b) == yes, "Map.count")
    .invariant(Foldable.count(used, (b) => b) == yes, "Foldable.count")
    .invariant(yes <= ops, "no more than there are")
    .while(ops < 100)
    .api_(U.use, (leaf, b) => {
      check(isNone(used[leaf]), "unused");
      return [ 0, (k) => {
        used[leaf] = b;
        k(null);
        return [ ops + 1, b ? yes + 1 : yes ];
      } ];
    })
    .api_(U.drop, (leaf) => {
      check(used[leaf].match({ None: () => false, Some: (b) => !b }), "a no");
      check(yes < ops);
      return [ 0, (k) => {
        delete used[leaf];
        k(null);
        return [ ops - 1, yes ];
      } ];
    });
  assert(ops >= 100);
  // The size of an array is in the contract, and is as before
  assert(array(UInt, [ 1, 2, 3 ]).count((x) => x > 1) == 2);
  assert(Foldable.size(array(UInt, [ 1, 2, 3 ])) == 3);
  commit();
  exit();
});
