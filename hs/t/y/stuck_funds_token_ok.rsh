"reach 0.1";
// expect: no warning. As stuck_funds_token, and the token can leave too.
export const main = Reach.App(() => {
  setOptions({ connectors: [ETH] });
  const A = Participant("A", { tok: Token, n: UInt });
  const U = API("U", { put: Fun([UInt], Null), out: Fun([UInt], Null) });
  init();
  A.only(() => {
    const tok = declassify(interact.tok);
  });
  A.publish(tok);
  const [e, t] = parallelReduce([0, 0])
    .invariant(balance() == e && balance(tok) == t)
    .while(true)
    .paySpec([tok])
    .api_(U.put, (n) => {
      check(n <= UInt.max - e && n <= UInt.max - t);
      return [[n, [n, tok]], (k) => {
        k(null);
        return [e + n, t + n];
      }];
    })
    .api_(U.out, (n) => {
      check(n <= e && n <= t);
      return [[0, [0, tok]], (k) => {
        transfer([n, [n, tok]]).to(this);
        k(null);
        return [e - n, t - n];
      }];
    });
  commit();
});
