'reach 0.1';

// Too large to deploy, so `--sol` must refuse it and leave no files
export const main = Reach.App(() => {
  setOptions({ connectors: [ETH] });
  const D = Participant('D', { x: UInt });
  init();
  D.only(() => { const x = declassify(interact.x); });
  const N = 25;
  Array.iota(N).forEach((i) => {
    D.publish(x).pay(x);
    commit();
    D.publish();
    transfer(x).to(D);
    commit();
  });
  exit();
});
