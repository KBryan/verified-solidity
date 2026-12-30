'reach 0.1';
// Bob sends, and only Carol checked. Nothing contradicts anything here.
export const main = Reach.App(() => {
  const A = Participant('Alice', { p: UInt });
  const B = Participant('Bob', {});
  const C = Participant('Carol', {});
  init();
  A.only(() => { const p = declassify(interact.p); });
  A.publish(p);
  commit();
  C.only(() => { assume(p == 2); });
  B.publish();
  require(p == 2, "p is 2");
  commit();
});
