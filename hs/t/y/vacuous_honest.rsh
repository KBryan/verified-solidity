'reach 0.1';
// expect: line 12, less, honest
// Only the local code of A matters here: when nobody is honest, the contract
// checks one condition, and that can hold.
export const main = Reach.App(() => {
  setOptions({ connectors: [ETH] });
  const A = Participant('A', { x: UInt });
  init();
  A.only(() => {
    const x = declassify(interact.x);
    assume(x > 5, "more");
    assume(x < 3, "less");
  });
  A.publish(x);
  require(x < 9, "small");
  commit();
});
