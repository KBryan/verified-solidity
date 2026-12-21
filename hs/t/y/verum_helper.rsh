'reach 0.1';
// A .rsh module imported by verum_lib.verum.
export const triple = (x) => x * 3;
export const main = Reach.App(() => {
  setOptions({ connectors: [ETH] });
  const A = Participant('A', {});
  init();
  A.publish();
  commit();
  exit();
});
