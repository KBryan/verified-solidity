'reach 0.1';
// After the first step, lastConsensusTime() can be used in a loop invariant.
export const main = Reach.App(() => {
  const A = Participant('A', {});
  init();
  A.publish();
  commit();
  A.publish();
  var [ last ] = [ 0 ];
  invariant(balance() == 0
    && lastConsensusTime() <= thisConsensusTime()
    && last <= thisConsensusTime(), "time does not go back");
  while ( true ) {
    commit();
    A.publish();
    assert(thisConsensusTime() >= last, "time in a loop");
    [ last ] = [ thisConsensusTime() ];
    continue;
  }
  commit();
});
