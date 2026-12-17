'reach 0.1';
export const main = Reach.App(() => {
  setOptions({ connectors: [ETH] });
  const A = Participant('A', { d: BytesDyn, n: UInt });
  init();

  A.only(() => {
    const d = declassify(interact.d);
    const n = declassify(interact.n);
  });
  A.publish(d, n);
  const b = BytesDyn.slice(d, 0, n);
  commit();

  exit();
});
