'reach 0.1';
export const main = Reach.App(() => {
  setOptions({ connectors: [ETH] });
  const A = Participant('A', { c: Bytes(4) });
  init();
  A.only(() => { const c = declassify(interact.c); });
  A.publish(c);
  const r = Contract.evmRead({ code: c, takes: [UInt], gives: UInt, example: [[7], 7] });
  const _ = r(1);
  commit();
  exit();
});
