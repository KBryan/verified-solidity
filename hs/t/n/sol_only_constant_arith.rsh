'reach 0.1';

// As constant_arith_verum.verum, in Reach: `--sol` verifies arithmetic.
export const main = Reach.App(() => {
  setOptions({ connectors: [ETH] });
  const A = Participant('A', { x: UInt, y: UInt });
  init();
  A.only(() => {
    const x = declassify(interact.x);
    const y = declassify(interact.y);
  });
  A.publish(x, y);
  require(x == (3 - 7) + 9, "x");
  require(y < 7 / 0, "y");
  commit();
  exit();
});
