"reach 0.1";
// expect: nobody. As stuck_funds_burn, but the tokens that it makes stay.
export const main = Reach.App(() => {
  setOptions({ connectors: [ETH] });
  const A = Participant("A", {  });
  const U = API("U", { burn: Fun([UInt], Null) });
  init();
  A.publish();
  const tok = new Token({ supply: 1000 });
  const t = parallelReduce(1000)
    .invariant(balance() == 0 && balance(tok) == t && t == tok.supply() && !tok.destroyed())
    .while(true)
    .api_(U.burn, (n) => {
      check(n <= t);
      return [(k) => {
        k(null);
        return t;
      }];
    });
  commit();
});
