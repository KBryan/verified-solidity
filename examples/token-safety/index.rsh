'reach 0.1';

// Contracts whose tokens, remote contracts and children call back while a step
// runs. See README.md.

// Pays at most three claims from 20 tokens.
export const main = Reach.App(() => {
  setOptions({ connectors: [ETH] });
  const D = Participant('Deployer', { tok: Token });
  const A = API({
    claim: Fun([], Null),
    claimFor: Fun([Address], Null),
    put: Fun([], Null),
    end: Fun([], Null),
  });
  const V = View({ claims: UInt });
  init();
  D.only(() => { const tok = declassify(interact.tok); });
  D.publish(tok);
  commit();
  D.pay([[20, tok]]);
  const none = [0, [0, tok]];
  const [claims, held] = parallelReduce([0, 20])
    .define(() => { V.claims.set(claims); })
    .invariant(balance() == 0 && balance(tok) == held && claims <= 3)
    .invariant(claims < 3 ? held >= 2 * (3 - claims) : true)
    .while(claims < 3)
    .paySpec([tok])
    .api_(A.claim, () => [none, (k) => {
      transfer(1, tok).to(this);
      k(null);
      return [claims + 1, held - 1];
    }])
    // Two transfers in one step.
    .api_(A.claimFor, (other) => [none, (k) => {
      transfer(1, tok).to(other);
      transfer(1, tok).to(this);
      k(null);
      return [claims + 1, held - 2];
    }])
    .api_(A.put, () => {
      check(held < 1000);
      return [[0, [1, tok]], (k) => {
        k(null);
        return [claims, held + 1];
      }];
    })
    .api_(A.end, () => [none, (k) => {
      k(null);
      return [3, held];
    }]);
  transfer(held, tok).to(D);
  commit();
  exit();
});

// Pays one token, calls another contract, and pays another token, at most
// three times.
export const mixed = Reach.App(() => {
  setOptions({ connectors: [ETH] });
  const D = Participant('Deployer', { tok1: Token, tok2: Token, ctc: Contract });
  const A = API({ go: Fun([], Null) });
  const V = View({ times: UInt });
  init();
  D.only(() => {
    const [tok1, tok2, ctc] = declassify([interact.tok1, interact.tok2, interact.ctc]);
    assume(tok1 != tok2);
  });
  D.publish(tok1, tok2, ctc);
  require(tok1 != tok2);
  commit();
  D.pay([[20, tok1], [20, tok2]]);
  const times = parallelReduce(0)
    .define(() => { V.times.set(times); })
    .invariant(balance() == 0 && times <= 3)
    .invariant(balance(tok1) == (times <= 3 ? 20 - times : 0))
    .invariant(balance(tok2) == (times <= 3 ? 20 - times : 0))
    .while(times < 3)
    .paySpec([tok1, tok2])
    .api_(A.go, () => [[0, [0, tok1], [0, tok2]], (k) => {
      transfer(1, tok1).to(this);
      remote(ctc, { f: Fun([], Null) }).f();
      transfer(1, tok2).to(this);
      k(null);
      return times + 1;
    }]);
  transfer([[20 - times, tok1], [20 - times, tok2]]).to(D);
  commit();
  exit();
});

// Makes at most three children, and pays for each.
export const children = Reach.App(() => {
  setOptions({ connectors: [ETH] });
  const D = Participant('Deployer', { to: Address });
  const A = API({ make: Fun([], Null) });
  const V = View({ made: UInt });
  init();
  const code = ContractCode({ ETH: 'Child.sol:Child' });
  D.only(() => { const to = declassify(interact.to); });
  D.publish(to).pay(20);
  const made = parallelReduce(0)
    .define(() => { V.made.set(made); })
    .invariant(made <= 3)
    .invariant(balance() == (made <= 3 ? 20 - made : 0))
    .while(made < 3)
    .api_(A.make, () => [0, (k) => {
      const child = new Contract(code, {})(to);
      transfer(1).to(this);
      k(null);
      return made + 1;
    }]);
  transfer(20 - made).to(D);
  commit();
  exit();
});

// Pays a token that it was sent before it was made, in its constructor.
export const early = Reach.App(() => {
  setOptions({ connectors: [ETH] });
  const D = Participant('Deployer', { tok: Token, to: Address });
  init();
  D.only(() => { const [tok, to] = declassify([interact.tok, interact.to]); });
  D.publish(tok, to);
  const x = getUntrackedFunds(tok);
  transfer(x, tok).to(to);
  commit();
  D.publish();
  commit();
  exit();
});

// Makes, pays, burns and destroys a token of its own.
export const own = Reach.App(() => {
  setOptions({ connectors: [ETH] });
  const D = Participant('Deployer', {});
  init();
  D.publish();
  const tok = new Token({ supply: 10 });
  commit();
  D.publish();
  transfer(4, tok).to(D);
  tok.burn(6);
  commit();
  D.pay([[4, tok]]);
  tok.burn(4);
  tok.destroy();
  commit();
  exit();
});
