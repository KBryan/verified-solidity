'reach 0.1';
export const main = Reach.App(() => {
  setOptions({ connectors: [ETH] });
  const A = Participant('A', { n: UInt });
  init();
  A.only(() => { const n = declassify(interact.n); });
  A.publish(n);
  const r = Contract.evmRead({ address: n, takes: [UInt], gives: UInt, example: [[7], 7] });
  const _ = r(1);
  commit();
  exit();
});
