'reach 0.1';
// An app that deploys one that deploys another, for the check of
// `vr_deploys` in scripts/check-mainnet-readiness.py. Not a contract to use.
const Baby = Reach.App(() => {
  setOptions({ connectors: [ETH] });
  const A = Participant('A', { x: UInt });
  init();
  A.only(() => { const x = declassify(interact.x); });
  A.publish(x);
  commit();
  exit();
});
const Kid = Reach.App(() => {
  setOptions({ connectors: [ETH] });
  const A = Participant('A', { x: UInt });
  init();
  A.only(() => { const x = declassify(interact.x); });
  A.publish(x);
  const b = new Contract(Baby)();
  commit();
  exit();
});
export const main = Reach.App(() => {
  setOptions({ connectors: [ETH] });
  const A = Participant('A', { x: UInt });
  init();
  A.only(() => { const x = declassify(interact.x); });
  A.publish(x);
  const kid = new Contract(Kid)();
  commit();
  exit();
});
