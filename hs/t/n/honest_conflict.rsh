'reach 0.1';
// Only Bob sends, so what Carol assumes says nothing about this step. Her
// assumption contradicts Bob's, and must not prove the claim for free.
export const main = Reach.App(() => {
  const A = Participant('Alice', { p: UInt });
  const B = Participant('Bob', { x: UInt });
  const C = Participant('Carol', {});
  init();
  A.only(() => { const p = declassify(interact.p); });
  A.publish(p);
  commit();
  B.only(() => { const x = declassify(interact.x); assume(p == 1); });
  C.only(() => { assume(p == 2); });
  B.publish(x);
  require(x < 5, "x is small");
  commit();
});
