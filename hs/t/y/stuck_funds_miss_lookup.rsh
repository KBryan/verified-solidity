"reach 0.1";
// expect: no warning. A known limit: the account is looked up in the step itself.
export const main = Reach.App(() => {
  setOptions({ connectors: [ETH] });
  const A = Participant("A", { who: Array(Address, 2) });
  const U = API("U", { pay: Fun([UInt], Null), out: Fun([], Null) });
  init();
  A.only(() => {
    const who = declassify(interact.who);
  });
  A.publish(who);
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
        enforce(this == who[0]);
        transfer(t).to(this);
        k(null);
        return 0;
      }];
    });
  commit();
});
