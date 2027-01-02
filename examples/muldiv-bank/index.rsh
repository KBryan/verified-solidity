'reach 0.1';

// `muldiv(shares, 2, 2)` looks like `shares`. On Ethereum it is not, if
// `shares * 2` wraps: 2^255 shares would cost nothing. The verifier demands a
// bound on the product, which `check` gives here.
export const main = Reach.App(() => {
  setOptions({ connectors: [ETH] });
  const Deployer = Participant('Deployer', {});
  const Saver = API('Saver', {
    deposit: Fun([UInt], Null),
    withdraw: Fun([UInt], Null),
  });
  const Bank = View('Bank', { sharesOf: Fun([Address], UInt) });

  init();
  Deployer.publish();

  const RATE = 2;
  const SCALE = 2;
  const cost = (n) => muldiv(n, RATE, SCALE);

  const shares = new Map(UInt);
  const sharesOf = (who) => fromSome(shares[who], 0);
  Bank.sharesOf.set(sharesOf);

  const [ held ] =
    parallelReduce([ 0 ])
      .invariant(balance() == held, "every share is backed")
      .while(true)
      .api_(Saver.deposit, (n) => {
        check(n <= UInt.max / RATE, "too many shares");
        return [ cost(n), (k) => {
          assert(cost(n) == n, "a share costs what it is worth");
          enforce(sharesOf(this) <= UInt.max - n, "account overflow");
          shares[this] = sharesOf(this) + n;
          k(null);
          return [ held + n ];
        } ];
      })
      .api_(Saver.withdraw, (n) => {
        check(n <= sharesOf(this), "more than you have");
        return [ (k) => {
          enforce(n <= held, "more than the bank holds");
          shares[this] = sharesOf(this) - n;
          transfer(n).to(this);
          k(null);
          return [ held - n ];
        } ];
      });
  commit();
  exit();
});

// `verifyMuldiv` in a consensus step is a `require`. The contract must check
// it, because whoever publishes need not use the frontend.
export const guard = Reach.App(() => {
  setOptions({ connectors: [ETH] });
  const A = Participant('A', { args: Tuple(UInt, UInt) });
  const V = View('V', { quotient: UInt });
  init();
  A.only(() => {
    const [ x, y ] = declassify(interact.args);
    verifyMuldiv(x, y, 7);
    verifyMuldiv(3, y, 7);
  });
  A.publish(x, y);
  // Both divide by `y`, which the optimizer computes once. It can be 0.
  verifyMuldiv(x, y, 7);
  verifyMuldiv(3, y, 7);
  assert(y == 0 || x <= UInt.max / y, "the product fits");
  V.quotient.set(muldiv(x, y, 7));
  commit();
  A.publish();
  commit();
  exit();
});

// `safeMuldiv` leaves its checks to the contract. That the divisor is not zero
// is one of them, also where the quotient would need no division.
export const safe = Reach.App(() => {
  setOptions({ connectors: [ETH] });
  const A = Participant('A', { args: Tuple(UInt, UInt) });
  const V = View('V', { quotient: UInt });
  init();
  A.only(() => {
    const [ x, y ] = declassify(interact.args);
  });
  A.publish(x, y);
  V.quotient.set(safeMuldiv(x, y, x));
  commit();
  A.publish();
  commit();
  exit();
});
