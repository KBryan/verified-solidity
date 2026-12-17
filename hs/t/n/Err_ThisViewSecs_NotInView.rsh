'reach 0.1';
export const main = Reach.App(() => {
  setOptions({ connectors: [ETH] });
  const A = Participant('A', {});
  init();

  A.publish();
  const t = thisViewSecs();
  commit();

  exit();
});
