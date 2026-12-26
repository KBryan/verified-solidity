'reach 0.1';
// The pinned solc cannot compile for this one
export const main = Reach.App(() => {
  setOptions({ connectors: [ETH] });
  const A = Participant('A', { x: UInt, log: Fun([UInt], Null) });
  init();
  const childCode = ContractCode({ ETH: {
    sol: 'sol_companion_evm_child.sol:Child',
    evmVersion: 'osaka',
  } });
  A.only(() => { const x = declassify(interact.x); });
  A.publish(x);
  const mkChild = new Contract(childCode, {});
  const c = mkChild();
  const r = remote(c, { echo: Fun([UInt], UInt) }).echo(x);
  commit();
  A.interact.log(r);
  exit();
});
