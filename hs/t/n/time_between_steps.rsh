'reach 0.1';
// Two steps can be in one block, and any number of blocks can be between them.
export const main = Reach.App(() => {
  const A = Participant('A', {});
  init();
  A.publish();
  const t0 = thisConsensusTime();
  commit();
  A.publish();
  const t1 = thisConsensusTime();
  assert(t1 > t0, "a later block");
  assert(t1 <= t0 + 1, "at most one block later");
  assert(thisConsensusSecs() <= lastConsensusSecs() + 1, "at most a second later");
  commit();
});
