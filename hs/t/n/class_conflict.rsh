'reach 0.1';
// Two members can have different values, so the second check is no contradiction,
// and does not prove anything that follows.
export const main = Reach.App(() => {
  setOptions({ connectors: [ETH] });
  const A = Participant('Alice', { p: UInt });
  const C = ParticipantClass('Carol', { x: UInt, n: UInt });
  init();
  A.publish();
  commit();
  C.only(() => { const _x = interact.x; const x1 = declassify(_x); });
  C.publish(x1);
  commit();
  C.only(() => { const x2 = declassify(_x); assume(x2 != x1); });
  C.publish(x2);
  require(x2 != x1, "others only");
  require(x1 == 77, "nonsense");
  commit();
});
