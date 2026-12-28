'reach 0.1';
// Time does not go back: between steps, in a loop, and after it.
export const main = Reach.App(() => {
  const A = Participant('A', {});
  init();
  A.publish();
  const [ t0, s0 ] = [ thisConsensusTime(), thisConsensusSecs() ];
  enforce(t0 <= UInt.max - 100, "t0 + 100 fits");
  commit();
  A.publish();
  assert(thisConsensusTime() >= t0, "time");
  assert(thisConsensusSecs() >= s0, "seconds");
  assert(lastConsensusTime() == t0, "the step before");
  var [ last ] = [ thisConsensusTime() ];
  invariant(balance() == 0 && last == thisConsensusTime() && last >= t0);
  while ( last < t0 + 100 ) {
    commit();
    A.publish();
    assert(thisConsensusTime() >= last, "time in a loop");
    [ last ] = [ thisConsensusTime() ];
    continue;
  }
  commit();
  A.publish();
  assert(thisConsensusTime() >= t0 + 100, "time after a loop");
  commit();
});
