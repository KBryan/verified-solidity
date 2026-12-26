'reach 0.1';

// Claims in an invariant are proved where the loop is entered and continued,
// and hold in it and after it. t/n/sol_only_invariant_*.rsh have false ones.
export const main = Reach.App(() => {
  setOptions({ connectors: [ETH] });
  const A = Participant('A', { x: UInt });
  init();
  A.only(() => {
    const x = declassify(interact.x);
    assume(x <= UInt.max / 2);
  });
  A.publish(x);
  require(x <= UInt.max / 2);
  const bound = (i) => {
    require(x <= UInt.max / 2);
    enforce(i <= 3, "i");
    verifyMuldiv(x, 2, 2);
    return true;
  };
  var [ i ] = [ 0 ];
  invariant(balance() == 0 && bound(i));
  while (i < 3) {
    commit();
    A.publish();
    assert(muldiv(x, 2, 2) == x, "in the loop");
    [ i ] = [ i + 1 ];
    continue;
  }
  assert(i == 3 && x * 2 >= x, "after the loop");
  commit();
});
