'reach 0.1';
// A companion can be compiled for a later EVM than the program (issue #14)
export const main = Reach.App(() => {
  setOptions({ connectors: [ETH] });
  const A = Participant('A', { x: UInt, log: Fun([UInt], Null) });
  init();
  const childCode = ContractCode({ ETH: {
    sol: 'sol_companion_cancun_child.sol:Child',
    evmVersion: 'cancun',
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
