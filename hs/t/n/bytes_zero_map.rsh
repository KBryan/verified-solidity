'reach 0.1';
// A map has no place for a `Bytes(0)` either.
export const main = Reach.App(() => {
  setOptions({ connectors: [ETH] });
  const A = Participant('A', {});
  init();
  A.publish();
  const m = new Map(Bytes(0), UInt);
  m[''] = 1;
  commit();
  A.publish();
  commit();
});
