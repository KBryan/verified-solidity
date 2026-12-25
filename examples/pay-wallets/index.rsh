'reach 0.1';

// Contracts that pay ether to recipients that do more than take it. See
// README.md.

// Pays at most three claims from 20 wei.
export const main = Reach.App(() => {
  setOptions({ connectors: [ETH] });
  const D = Participant('Deployer', {});
  const A = API({
    claim: Fun([], Null),
    claimFor: Fun([Address], Null),
    take: Fun([UInt], Null),
    put: Fun([], Null),
    end: Fun([], Null),
  });
  const V = View({ claims: UInt });
  init();
  D.publish().pay(20);
  const [claims, held] = parallelReduce([0, 20])
    .define(() => { V.claims.set(claims); })
    .invariant(balance() == held && claims <= 3)
    .invariant(claims < 3 ? held >= 2 * (3 - claims) : true)
    .while(claims < 3)
    .api_(A.claim, () => [0, (k) => {
      transfer(1).to(this);
      k(null);
      return [claims + 1, held - 1];
    }])
    // Two payments in one step.
    .api_(A.claimFor, (other) => [0, (k) => {
      transfer(1).to(other);
      transfer(1).to(this);
      k(null);
      return [claims + 1, held - 2];
    }])
    // Pays an amount that is known only when it runs, and may be 0.
    .api_(A.take, (amt) => {
      check(claims < 2 && amt <= 1);
      return [0, (k) => {
        transfer(amt).to(this);
        k(null);
        return [claims + 1, held - amt];
      }];
    })
    .api_(A.put, () => {
      check(held < 1000);
      return [1, (k) => {
        k(null);
        return [claims, held + 1];
      }];
    })
    .api_(A.end, () => [0, (k) => {
      k(null);
      return [3, held];
    }]);
  transfer(held).to(D);
  commit();
  exit();
});

// Pays out whatever ether it is sent, and makes a remote call without a bill.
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
      transfer(x).to(this);
      k(x);
      return true;
    }])
    .api_(A.quiet, () => [0, (k) => {
      remote(ctc, { f: Fun([], Null) }).f();
      k(null);
      return true;
    }])
    // Pays in the step that ends the program.
    .api_(A.end, () => [0, (k) => {
      const x = getUntrackedFunds();
      transfer(x).to(this);
      k(null);
      return false;
    }]);
  commit();
  exit();
});

// Pays ether and a token, calls another contract, and pays ether again, in one
// step, at most three times. The call may send ether back.
export const mixed = Reach.App(() => {
  setOptions({ connectors: [ETH] });
  const D = Participant('Deployer', { tok: Token, ctc: Contract });
  const A = API({ go: Fun([], Null) });
  const V = View({ times: UInt });
  init();
  D.only(() => { const [tok, ctc] = declassify([interact.tok, interact.ctc]); });
  D.publish(tok, ctc);
  commit();
  D.pay([20, [20, tok]]);
  const times = parallelReduce(0)
    .define(() => { V.times.set(times); })
    .invariant(times <= 3)
    .invariant(balance() == (times <= 3 ? 20 - 2 * times : 0))
    .invariant(balance(tok) == (times <= 3 ? 20 - times : 0))
    .while(times < 3)
    .paySpec([tok])
    .api_(A.go, () => [[0, [0, tok]], (k) => {
      transfer(1).to(this);
      transfer(1, tok).to(this);
      const got = remote(ctc, { f: Fun([], Null) }).f.withBill()();
      transfer(got[0]).to(this);
      transfer(1).to(this);
      k(null);
      return times + 1;
    }]);
  transfer([20 - 2 * times, [20 - times, tok]]).to(D);
  commit();
  exit();
});

// Pays in its constructor.
export const early = Reach.App(() => {
  setOptions({ connectors: [ETH] });
  const D = Participant('Deployer', { to: Address });
  init();
  D.only(() => { const to = declassify(interact.to); });
  D.publish(to).pay(5);
  transfer(5).to(to);
  commit();
  D.publish();
  commit();
  exit();
});
