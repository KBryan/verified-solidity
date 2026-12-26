'reach 0.1';
export const main = Reach.App(() => {
  setOptions({ connectors: [ETH] });
  const A = Participant('A', { n: UInt });
  const Small = Refine(UInt, (x) => x < 1000);
  init();
  A.only(() => { const n = declassify(interact.n); });
  A.publish(n);
  const r = Contract.evmRead({ address: 4, takes: [UInt], gives: Maybe(Small), example: [[7], Maybe(UInt).Some(7)] });
  const _ = r(1);
  commit();
  exit();
});
