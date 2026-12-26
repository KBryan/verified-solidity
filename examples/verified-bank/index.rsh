'reach 0.1';

// A shared pool of ether with one balance per account. Anyone may deposit,
// and withdraw up to what they have deposited.

export const main = Reach.App(() => {
  setOptions({ connectors: [ETH] });
  const Deployer = Participant('Deployer', {
    launched: Fun([Contract], Null),
  });
  const Saver = API('Saver', {
    deposit: Fun([UInt], UInt),
    withdraw: Fun([UInt], UInt),
  });
  const Bank = View('Bank', {
    total: UInt,
    savedBy: Fun([Address], UInt),
  });
  const Log = Events({
    Deposited: [Address, UInt],
    Withdrew: [Address, UInt],
  });

  init();

  Deployer.publish();
  Deployer.interact.launched(getContract());

  const saved = new Map(UInt);
  const savedBy = (who) => fromSome(saved[who], 0);
  Bank.savedBy.set(savedBy);

  // `Map.sum` cannot be proved, because its additions might overflow. This one
  // stops at UInt.max instead, so below that it is the exact sum. It is only
  // for the proof, and is not in the contract.
  const addUp = (a, b) =>
    b <= UInt.max && a <= UInt.max - b ? a + b : UInt.max;

  const [ total ] =
    parallelReduce([ 0 ])
      .define(() => { Bank.total.set(total); })
      .invariant(balance() == total, "balance is the total saved")
      .invariant(saved.reduce(0, addUp) == total, "the accounts add up")
      .invariant(total < UInt.max, "the sum is exact")
      .while(true)
      .api_(Saver.deposit, (amt) => {
        check(amt > 0, "empty deposit");
        check(amt < UInt.max - total, "the bank is full");
        return [ amt, (k) => {
          const now = savedBy(this) + amt;
          saved[this] = now;
          Log.Deposited(this, amt);
          k(now);
          return [ total + amt ];
        } ];
      })
      .api_(Saver.withdraw, (amt) => {
        check(amt <= savedBy(this), "more than you saved");
        return [ (k) => {
          const now = savedBy(this) - amt;
          saved[this] = now;
          transfer(amt).to(this);
          Log.Withdrew(this, amt);
          k(now);
          return [ total - amt ];
        } ];
      });
  commit();
  exit();
});
