'reach 0.1';
export const main = Reach.App(() => {
  setOptions({ connectors: [ETH] });
  const A = Participant('A', { x: UInt });
  init();

  A.only(() => {
    const x = declassify(interact.x);
  });
  A.publish(x);
  const h = Bytes.fromUInt(x, 33);
  commit();

  exit();
});
