'reach 0.1';
// expect: no warning
export const main = Reach.App(() => {
  setOptions({ connectors: [ETH] });
  const A = Participant('A', { x: UInt });
  init();
  A.publish();
  var i = 0;
  invariant(balance() == 0 && i <= 10);
  while (i < 10) {
    enforce(i < 20, "late");
    commit();
    A.publish();
    i = i + 1;
    continue;
  }
  commit();
});
