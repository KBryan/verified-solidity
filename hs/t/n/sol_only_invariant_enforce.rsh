'reach 0.1';

// The contract does not have the invariant, so nothing there checks a claim in
// it. It must be proved, and here somebody can publish an `x` that makes it
// false.
export const main = Reach.App(() => {
  setOptions({ connectors: [ETH] });
  const A = Participant('A', { x: UInt });
  init();
  A.only(() => {
    const x = declassify(interact.x);
    assume(x <= UInt.max / 2);
  });
  A.publish(x);
  const bound = () => {
    enforce(x <= UInt.max / 2);
    return true;
  };
  var [ i ] = [ 0 ];
  invariant(balance() == 0 && bound());
  while (i < 1) {
    commit();
    A.publish();
    [ i ] = [ i + 1 ];
    continue;
  }
  assert(x <= UInt.max / 2, "x is small");
  commit();
});
