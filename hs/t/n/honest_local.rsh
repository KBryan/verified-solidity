'reach 0.1';
// A claim in Carol's local code rests on her own assumptions only.
export const main = Reach.App(() => {
  const A = Participant('Alice', { p: UInt });
  const B = Participant('Bob', {});
  const C = Participant('Carol', { x: UInt });
  init();
  A.only(() => { const p = declassify(interact.p); });
  A.publish(p);
  commit();
  A.only(() => { assume(p == 1); });
  B.only(() => { assume(p == 2); });
  C.only(() => {
    const x = declassify(interact.x);
    assert(x < 3, "x is below 3");
  });
  C.publish(x);
  commit();
});
