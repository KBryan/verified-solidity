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

  const [ total ] =
    parallelReduce([ 0 ])
      .define(() => { Bank.total.set(total); })
      .invariant(balance() == total, "balance is the total saved")
      .while(true)
      .api_(Saver.deposit, (amt) => {
        check(amt > 0, "empty deposit");
        return [ amt, (k) => {
          // An account never exceeds what the bank holds, but the verifier
          // cannot sum a Map to see that.
          enforce(savedBy(this) <= UInt.max - amt, "account overflow");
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
          // The same fact again: the accounts sum to `total`.
          enforce(amt <= total, "more than the bank holds");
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
