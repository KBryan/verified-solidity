"reach 0.1";
// expect: no warning. The tokens that the program makes can be burned.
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
        tok.burn(n);
        k(null);
        return t - n;
      }];
    });
  commit();
});
