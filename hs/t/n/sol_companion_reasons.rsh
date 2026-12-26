'reach 0.1';
// A companion that solc rejects for one reason with the IR and for another
// without it: the error must give each
export const main = Reach.App(() => {
  setOptions({ connectors: [ETH] });
  const A = Participant('A', {});
  init();
  const childCode = ContractCode({ ETH: 'sol_companion_reasons_child.sol:Child' });
  A.publish();
  const mkChild = new Contract(childCode);
  const c = mkChild();
  commit();
  exit();
});
