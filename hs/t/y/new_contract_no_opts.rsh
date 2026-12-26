'reach 0.1';

// The options of `new Contract` can be left out, on every connector
export const main = Reach.App(() => {
  const A = Participant('A', {});
  init();
  const code = ContractCode({
    ETH: 'sol_companion_child.sol:Child',
    ALGO: {
      approval: 'new_contract_no_opts.teal',
      clearState: 'new_contract_no_opts.teal',
    },
  });
  A.publish();
  const c = (new Contract(code))();
  commit();
  A.publish();
  commit();
  exit();
});
