"reach 0.1";

// Anyone may withdraw up to the total, and is debited at most what they have.
// The assertion is false: whoever saved 1 can take what another saved.
export const main = Reach.App(() => {
  setOptions({ connectors: [ETH] });
  const A = Participant("A", {});
  const U = API("U", { deposit: Fun([UInt], Null), withdraw: Fun([UInt], Null) });
  init();
  A.publish();
  const m = new Map(UInt);
  const bal = (w) => fromSome(m[w], 0);
  const t = parallelReduce(0)
    .invariant(balance() == t)
    .while(true)
    .api_(U.deposit, (n) => {
      check(n <= UInt.max - t);
      return [n, (k) => { enforce(bal(this) <= UInt.max - n); m[this] = bal(this) + n; k(null); return t + n; }];
    })
    .api_(U.withdraw, (n) => {
      check(n <= t);
      return [0, (k) => {
        const old = bal(this);
        const left = old >= n ? old - n : 0;
        assert(n <= old, "nobody takes more than they have");
        m[this] = left;
        transfer(n).to(this);
        k(null);
        return t - n;
      }];
    });
  commit();
});
