'reach 0.1';
// In a loop too, a step can be in the block of the step before.
export const main = Reach.App(() => {
  const A = Participant('A', {});
  init();
  A.publish();
  var [ last ] = [ thisConsensusTime() ];
  invariant(balance() == 0 && last == thisConsensusTime());
  while ( true ) {
    commit();
    A.publish();
    assert(thisConsensusTime() > last, "a later block");
    [ last ] = [ thisConsensusTime() ];
    continue;
  }
  commit();
});
