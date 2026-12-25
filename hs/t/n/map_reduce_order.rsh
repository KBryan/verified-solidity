"reach 0.1";

// The reduction gives the last entry, and nothing says which one that is.
// After two accounts have paid, `take` may leave some of the balance behind.
// t/y/map_reduce_order.rsh has reductions that do not depend on the order.
export const main = Reach.App(() => {
  const A = Participant("A", {});
  const U = API("U", { set: Fun([UInt], Null), take: Fun([], Null) });
  init();
  A.publish();
  const m = new Map(UInt);
  const [last, open] = parallelReduce([0, true])
    .invariant(balance() == (open ? last : 0))
    .invariant(m.reduce(0, (a, b) => b) == last, "last")
    .while(open)
    .api_(U.set, (n) => [n, (k) => { transfer(last).to(this); m[this] = n; k(null); return [n, true]; }])
    .api_(U.take, () => [0, (k) => { transfer(fromSome(m[this], last)).to(this); k(null); return [last, false]; }]);
  commit();
});
