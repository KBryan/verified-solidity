'reach 0.1';

// A loop over `Array.range` whose body only writes a map and emits an
// event compiles to a loop in the contract, not one copy of the body per
// element. `fill(base)` sets m[i] = base + i and emits `wrote(i, base + i)`
// for the even i below 6; foundry-test/ checks the map and the events.
export const main = Reach.App(() => {
  setOptions({ connectors: [ETH, ALGO] });
  const D = Participant('D', {});
  const P = API({ fill: Fun([UInt], Null) });
  const V = View({ get: Fun([UInt], UInt) });
  const E = Events({ wrote: [UInt, UInt] });
  init();
  D.publish();
  const m = new Map(UInt, UInt);
  V.get.set((k) => fromSome(m[k], 0));
  const _ = parallelReduce(0)
    .invariant(balance() == 0)
    .while(true)
    .api_(P.fill, (base) => {
      check(base < 1000);
      return [(k) => {
        Array.range(6).forEach((i) => {
          if (i % 2 == 0) {
            m[i] = base + i;
            E.wrote(i, base + i);
          }
        });
        k(null);
        return 0;
      }];
    });
  commit();
});
