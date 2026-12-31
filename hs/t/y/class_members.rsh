'reach 0.1';
// What is known of a member of a class: what it checked itself, and that the
// same address is the same member.

export const history = Reach.App(() => {
  setOptions({ connectors: [ETH] });
  const A = Participant('Alice', { p: UInt });
  const C = ParticipantClass('Carol', { x: UInt, n: UInt });
  init();
  A.publish();
  commit();
  C.only(() => { const _x = interact.x; const x1 = declassify(_x); assume(_x < 5); });
  C.publish(x1);
  commit();
  C.only(() => { const x2 = declassify(_x); });
  C.publish(x2);
  require(x2 < 5, "small");
  commit();
});

export const ownCheck = Reach.App(() => {
  setOptions({ connectors: [ETH] });
  const A = Participant('Alice', { p: UInt });
  const C = ParticipantClass('Carol', { x: UInt, n: UInt });
  init();
  A.publish();
  commit();
  C.only(() => { const _x = interact.x; const x1 = declassify(_x); });
  C.publish(x1);
  commit();
  C.only(() => { const x2 = declassify(_x); assume(x1 == x2); });
  C.publish(x2);
  require(x1 == x2, "same");
  commit();
});

export const sameMember = Reach.App(() => {
  setOptions({ connectors: [ETH] });
  const A = Participant('Alice', { p: UInt });
  const C = ParticipantClass('Carol', { x: UInt, n: UInt });
  init();
  A.publish();
  commit();
  C.only(() => { const _x = interact.x; const x1 = declassify(_x); });
  C.publish(x1);
  const f = this;
  commit();
  C.only(() => { const x2 = declassify(_x); assume(this == f); });
  C.publish(x2);
  require(this == f, "first member");
  require(x1 == x2, "same");
  commit();
});

export const another = Reach.App(() => {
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
  commit();
});
