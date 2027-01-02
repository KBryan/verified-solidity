'reach 0.1';
// In a loop, lastConsensusTime() is the time of the step before this one.
// A round's time can be later than it, so this invariant is false.
export const main = Reach.App(() => {
  const A = Participant('A', {});
  init();
  A.publish();
  commit();
  A.publish();
  var [ last ] = [ 0 ];
  invariant(balance() == 0 && last <= lastConsensusTime(), "last is not after the step before");
  while ( true ) {
    commit();
    A.publish();
    [ last ] = [ thisConsensusTime() ];
    continue;
  }
  commit();
});
