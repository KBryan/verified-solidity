'reach 0.1';
// Bob's `didPublish` is `true` where Alice's is `false`. That is no
// contradiction, so nothing follows from it.

export const main = Reach.App(() => {
  setOptions({ connectors: [ETH, ALGO] });
  const A = Participant('Alice', { p: UInt });
  const B = Participant('Bob', {});
  init();
  A.only(() => { const p = declassify(interact.p); });
  A.publish(p);
  commit();
  B.publish();
  B.only(() => { const won = didPublish(); });
  A.only(() => { const lost = !didPublish(); });
  commit();
  A.only(() => { assume(lost); });
  A.publish();
  commit();
  B.only(() => { assume(won); });
  B.publish();
  require(p == 77, 'nonsense');
  commit();
});
