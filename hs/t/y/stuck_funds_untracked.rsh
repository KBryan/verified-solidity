"reach 0.1";
// expect: no warning. A step that collects untracked funds pays out too.
export const main = Reach.App(() => {
  setOptions({ connectors: [ETH] });
  const A = Participant("A", {  });
  const U = API("U", { pay: Fun([UInt], Null), out: Fun([], Null) });
  init();
  A.publish();
  const t = parallelReduce(0)
    .invariant(balance() == t)
    .while(true)
    .api_(U.pay, (n) => {
      check(n <= UInt.max - t);
      return [n, (k) => {
        k(null);
        return t + n;
      }];
    })
    .api_(U.out, () => {
      return [(k) => {
        const x = getUntrackedFunds();
        transfer(x).to(this);
        transfer(t).to(this);
        k(null);
        return 0;
      }];
    });
  commit();
});
