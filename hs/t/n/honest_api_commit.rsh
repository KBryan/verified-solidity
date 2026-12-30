'reach 0.1';
// What an API's local code checks in a consensus step says nothing about who
// calls the API after that step.
export const main = Reach.App(() => {
  setOptions({ connectors: [ETH] });
  const A = Participant('Alice', { p: UInt });
  const F = API('F', { f: Fun([UInt], Null) });
  init();
  A.only(() => { const p = declassify(interact.p); });
  A.publish(p);
  F.f.only(() => { assume(p == 1); });
  commit();
  const [[y], k] = call(F.f).assume((y) => { assert(p < 2, "p is small"); });
  require(p == 1, "p is 1");
  k(null);
  commit();
});
