'reach 0.1';
// A contract could never create this companion, because it is too large
export const main = Reach.App(() => {
  setOptions({ connectors: [ETH] });
  const A = Participant('A', {});
  init();
  const childCode = ContractCode({ ETH: 'sol_companion_too_large_child.sol:Child' });
  A.publish();
  const mkChild = new Contract(childCode, {});
  const c = mkChild();
  commit();
  exit();
});
