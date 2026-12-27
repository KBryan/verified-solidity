'reach 0.1';
// Nothing is known about the block of the first step.
export const main = Reach.App(() => {
  const A = Participant('A', {});
  init();
  A.publish();
  assert(thisConsensusTime() == 0, "the first block");
  assert(thisConsensusSecs() == 0, "in 1970");
  commit();
});
