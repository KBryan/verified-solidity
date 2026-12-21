'reach 0.1';
// Verum lowering target: parallelReduce with `.api_`, state as a tuple.
export const main = Reach.App(() => {
  setOptions({ verifyArithmetic: true });
  setOptions({ connectors: [ETH] });
  const D = Participant("D", {});
  const U = API("U", { add: Fun([UInt], UInt) });
  init();
  D.publish();
  const [total] = parallelReduce([0])
    .invariant((balance() == total), "balance")
    .while(true)
    .api_(U.add, (amt) => { check((amt <= (UInt.max - total)), "too much"); return [amt, (k) => { k((total + amt)); return [(total + amt)]; }]; });
  commit();
  exit();
});
