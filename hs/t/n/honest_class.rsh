'reach 0.1';
// Whoever sends for a class need not be who ran its block before an earlier
// step. The same program with a `Participant` is in t/y/honest_senders.rsh.
export const main = Reach.App(() => {
  const A = Participant('Alice', { p: UInt });
  const C = ParticipantClass('Carol', {});
  init();
  A.only(() => { const p = declassify(interact.p); });
  A.publish(p);
  commit();
  C.only(() => { assume(p == 1); });
  A.publish();
  commit();
  C.publish();
  require(p == 1, "p is 1");
  commit();
});
