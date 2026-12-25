"reach 0.1";

// A token vault: the accounts add up to the balance. `Map.sum` cannot show it,
// because its own `+` might overflow; an addition that stops at UInt.max can.
export const main = Reach.App(() => {
  setOptions({ connectors: [ETH] });
  const A = Participant("A", { tok: Token });
  const U = API("U", { deposit: Fun([UInt], Null), withdraw: Fun([UInt], Null) });
  init();
  A.only(() => { const tok = declassify(interact.tok); });
  A.publish(tok);
  const m = new Map(UInt);
  const bal = (w) => fromSome(m[w], 0);
  const satAdd = (a, b) => b <= UInt.max && a <= UInt.max - b ? a + b : UInt.max;
  const t = parallelReduce(0)
    .invariant(balance() == 0 && balance(tok) == t, "balance")
    .invariant(m.reduce(0, satAdd) == t, "sum")
    .invariant(t < UInt.max, "below the cap")
    .while(true)
    .paySpec([tok])
    .api_(U.deposit, (n) => {
      check(n < UInt.max - t, "cap");
      return [[0, [n, tok]], (k) => {
        m[this] = bal(this) + n;
        k(null);
        return t + n;
      }];
    })
    .api_(U.withdraw, (n) => {
      check(n <= bal(this), "yours");
      return [[0, [0, tok]], (k) => {
        m[this] = bal(this) - n;
        transfer([0, [n, tok]]).to(this);
        k(null);
        return t - n;
      }];
    });
  commit();
});
