'reach 0.1';

// A map read used once must happen where the program puts it,
// before a later write to the same map.

export const main = Reach.App(() => {
  setOptions({ connectors: [ETH] });
  const D = Participant('D', {});
  const P = API({
    inc: Fun([UInt], Null),
    swap: Fun([UInt, UInt], UInt),
  });
  const V = View({ get: Fun([UInt], UInt) });
  init();
  D.publish();
  const m = new Map(UInt, UInt);
  V.get.set((k) => fromSome(m[k], 0));
  const _ = parallelReduce(0)
    .invariant(balance() == 0)
    .while(true)
    .api_(P.inc, (k) => {
      return [(ret) => {
        m[k] = fromSome(m[k], 25) % 1000 + 1;
        ret(null);
        return 0;
      }];
    })
    .api_(P.swap, (k, n) => {
      return [(ret) => {
        const old = fromSome(m[k], 0);
        m[k] = n;
        ret(old);
        return 0;
      }];
    });
  commit();
});
