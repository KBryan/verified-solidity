'reach 0.1';

// Three contracts that take ETH from outside their own functions, and one that
// calls another contract without taking any. See README.md.
const Remote = { f: Fun([], Null), g: Fun([], Null) };

// Takes ETH back from the calls that say so.
export const main = Reach.App(() => {
  setOptions({ connectors: [ETH] });
  const D = Participant('Deployer', { ctc: Contract });
  const A = API({
    quiet: Fun([], Null),
    withBill: Fun([], UInt),
    bill: Fun([], Null),
    raw: Fun([], Bool),
    both: Fun([], UInt),
  });
  init();
  D.only(() => { const ctc = declassify(interact.ctc); });
  D.publish(ctc);
  const r = remote(ctc, Remote);
  const take = () => {
    const [got, _] = r.g.withBill()();
    enforce(got < 1000);
    return got;
  };
  const [n] = parallelReduce([0])
    .invariant(balance() == n)
    .while(n < 1000)
    .api_(A.quiet, () => [0, (k) => { r.f(); k(null); return [n]; }])
    .api_(A.withBill, () => [0, (k) => { const got = take(); k(got); return [n + got]; }])
    .api_(A.bill, () => [0, (k) => { r.g.bill(5)(); k(null); return [n + 5]; }])
    .api_(A.raw, () => [0, (k) => {
      const [ok, _] = Contract.rawCall(ctc)(BytesDyn(''), 50000);
      k(ok);
      return [balance()];
    }])
    // One call that may bring ETH, then one that may not.
    .api_(A.both, () => [0, (k) => { const got = take(); r.f(); k(got); return [n + got]; }]);
  transfer(n).to(D);
  commit();
  exit();
});

// Makes a call that may not bring ETH, and no other.
export const quiet = Reach.App(() => {
  setOptions({ connectors: [ETH] });
  const D = Participant('Deployer', { ctc: Contract });
  const A = API({ quiet: Fun([], Null), end: Fun([], Null) });
  init();
  D.only(() => { const ctc = declassify(interact.ctc); });
  D.publish(ctc);
  const go = parallelReduce(true)
    .invariant(balance() == 0)
    .while(go)
    .api_(A.quiet, () => [0, (k) => { remote(ctc, Remote).f(); k(null); return true; }])
    .api_(A.end, () => [0, (k) => { k(null); return false; }]);
  commit();
  exit();
});

// Takes ETH back while it is being deployed.
export const early = Reach.App(() => {
  setOptions({ connectors: [ETH] });
  const D = Participant('Deployer', { ctc: Contract });
  init();
  D.only(() => { const ctc = declassify(interact.ctc); });
  D.publish(ctc);
  const [got, _] = remote(ctc, Remote).g.withBill()();
  commit();
  D.publish();
  transfer(got).to(D);
  commit();
  exit();
});

// Takes in ETH that anyone sent, until it ends. The call to `f` may not bring any.
export const untracked = Reach.App(() => {
  setOptions({ connectors: [ETH] });
  const D = Participant('Deployer', { ctc: Contract });
  const A = API({ sweep: Fun([], UInt), quiet: Fun([], Null), end: Fun([], Null) });
  init();
  D.only(() => { const ctc = declassify(interact.ctc); });
  D.publish(ctc);
  const go = parallelReduce(true)
    .invariant(balance() == 0)
    .while(go)
    .api_(A.sweep, () => [0, (k) => {
      const x = getUntrackedFunds();
      transfer(x).to(D);
      k(x);
      return true;
    }])
    .api_(A.quiet, () => [0, (k) => { remote(ctc, Remote).f(); k(null); return true; }])
    .api_(A.end, () => [0, (k) => { k(null); return false; }]);
  commit();
  exit();
});
