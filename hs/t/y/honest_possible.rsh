'reach 0.1';
// Two participants whose assumptions conflict do not make a step impossible,
// because one of them sends.
export const main = Reach.App(() => {
  setOptions({ connectors: [ETH] });
  const A = Participant('Alice', { p: UInt });
  const B = Participant('Bob', {});
  const C = Participant('Carol', {});
  init();
  A.only(() => { const p = declassify(interact.p); });
  A.publish(p);
  commit();
  B.only(() => { assume(p == 1); });
  C.only(() => { assume(p == 2); });
  B.publish();
  possible(p == 1, "Bob can send");
  commit();
});
