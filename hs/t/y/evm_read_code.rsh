'reach 0.1';

export const main = Reach.App(() => {
  setOptions({ connectors: [ETH] });
  const A = Participant('A', { n: UInt, see: Fun([UInt], Null) });
  init();
  // PUSH1 0, CALLDATALOAD, CLZ, PUSH1 0, MSTORE, PUSH1 32, PUSH1 0, RETURN
  const clz = Contract.evmRead({
    code: '0x6000351e60005260206000f3',
    takes: [UInt],
    gives: UInt,
    example: [[1], 255],
  });
  A.only(() => { const n = declassify(interact.n); });
  A.publish(n);
  const z = clz(n);
  enforce(z <= 256);
  assert(z < 257);
  commit();
  A.only(() => { interact.see(z); });
  A.publish();
  commit();
  exit();
});
