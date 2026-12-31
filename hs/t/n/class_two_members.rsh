'reach 0.1';
// Each member of a class has values of its own, and two members can send.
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
  C.only(() => { const x2 = declassify(_x); });
  C.publish(x2);
  require(x1 == x2, "same");
  commit();
});
