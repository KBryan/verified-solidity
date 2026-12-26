'reach 0.1';
export const main = Reach.App(() => {
  setOptions({ connectors: [ETH] });
  const A = Participant('A', {});
  const V = View({ f: Fun([UInt], UInt) });
  init();
  const r = Contract.evmRead({ address: 4, takes: [UInt], gives: UInt, example: [[7], 7] });
  A.publish();
  V.f.set((x) => r(x));
  commit();
  A.publish();
  commit();
  exit();
});
