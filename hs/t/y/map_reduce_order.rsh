"reach 0.1";

// None of these depends on the order of the entries. `at0` does not because no
// two entries have the same key. t/n/map_reduce_order.rsh has one that does.
export const main = Reach.App(() => {
  const A = Participant("A", {});
  const U = API("U", { set: Fun([UInt, UInt], Null) });
  init();
  A.publish();
  const m = new Map(UInt, UInt);
  const [at0, top] = parallelReduce([0, 0])
    .invariant(balance() == 0)
    .invariant(m.reduceWithKey(0, (z, k, v) => k == 0 ? v : z) == at0, "the entry at 0")
    .invariant(m.all((v) => v <= top), "all")
    .invariant(m.reduce(true, (z, v) => v <= top && z), "all, by hand")
    .while(true)
    .api_(U.set, (i, n) => [0, (k) => {
      m[i] = n;
      k(null);
      return [i == 0 ? n : at0, n > top ? n : top];
    }]);
  commit();
});
