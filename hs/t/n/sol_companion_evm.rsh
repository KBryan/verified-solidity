'reach 0.1';
// A companion that solc rejects however it is run: there must be an error, and
// no warning that it succeeds without optimization (issue #13)
export const main = Reach.App(() => {
  setOptions({ connectors: [ETH] });
  const A = Participant('A', {});
  init();
  const childCode = ContractCode({ ETH: 'sol_companion_evm_child.sol:Child' });
  A.publish();
  const mkChild = new Contract(childCode);
  const c = mkChild();
  commit();
  exit();
});
