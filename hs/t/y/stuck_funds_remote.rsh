"reach 0.1";
// expect: no warning. The tokens leave in a call to another contract.
export const main = Reach.App(() => {
  setOptions({ connectors: [ETH] });
  const A = Participant("A", { tok: Token, ctc: Contract });
  const U = API("U", { put: Fun([UInt], Null), out: Fun([UInt], Null) });
  init();
  A.only(() => {
    const [tok, ctc] = declassify([interact.tok, interact.ctc]);
  });
  A.publish(tok, ctc);
  const r = remote(ctc, { take: Fun([UInt], Null) });
  const t = parallelReduce(0)
    .invariant(balance() == 0 && balance(tok) == t)
    .while(true)
    .paySpec([tok])
    .api_(U.put, (n) => {
      check(n <= UInt.max - t);
      return [[0, [n, tok]], (k) => {
        k(null);
        return t + n;
      }];
    })
    .api_(U.out, (n) => {
      check(n <= t);
      return [[0, [0, tok]], (k) => {
        r.take.pay([0, [n, tok]])(n);
        k(null);
        return t - n;
      }];
    });
  commit();
});
