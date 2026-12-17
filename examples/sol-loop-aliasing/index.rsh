'reach 0.1';

// Regression test for the Solidity backend: a loop that builds a tuple on
// each iteration and stores it in an array. The tuple's memory object must
// be new on each iteration, or every entry ends up as the last one.
// foundry-test/Deploy.t.sol deploys the emitted contract and reads `ys`.
export const main = Reach.App(() => {
  const A = Participant('A', { xs: Array(UInt, 3) });
  const V = View({ ys: Array(Tuple(UInt, UInt), 3) });
  setOptions({ connectors: [ETH] });
  init();
  A.only(() => {
    const xs = declassify(interact.xs);
  });
  A.publish(xs);
  const ys = xs.map((x) => [x, x]);
  V.ys.set(ys);
  commit();
  A.publish();
  commit();
  exit();
});
