'reach 0.1';
// What a member of a class reads may come from another member.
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
  C.only(() => { const x2 = declassify(_x); assert(x1 == _x, "mine"); });
  C.publish(x2);
  commit();
});
