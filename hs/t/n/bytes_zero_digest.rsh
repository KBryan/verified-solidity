'reach 0.1';
// An empty string is a `Bytes(0)`, which Solidity does not have.
export const main = Reach.App(() => {
  setOptions({ connectors: [ETH] });
  const A = Participant('A', { x: UInt });
  const V = View('V', { f: Digest });
  init();
  A.only(() => { const x = declassify(interact.x); });
  A.publish(x);
  V.f.set(digest('', x));
  commit();
  A.publish();
  commit();
});
