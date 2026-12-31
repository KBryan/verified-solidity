'reach 0.1';
// Each member of a class has its own answer to `didPublish`: the one that sent
// first gets `true`, and another member can send next.

export const main = Reach.App(() => {
  setOptions({ connectors: [ETH, ALGO] });
  const A = Participant('Alice', {});
  const C = ParticipantClass('Carol', {});
  init();
  A.publish();
  commit();
  C.publish();
  C.only(() => { const did = didPublish(); });
  commit();
  C.only(() => { const did1 = did; });
  C.publish(did1);
  commit();
  C.only(() => { const did2 = did; });
  C.publish(did2);
  require(did1 == did2, 'same');
  commit();
});
