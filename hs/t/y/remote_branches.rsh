'reach 0.1';

// Remote calls inside branches keep the code after them single: each `if`
// here stays a local branch, with the balance merged after it, instead of
// copying the rest of the program into both of its branches (2^12 copies here).
export const main = Reach.App(() => {
  setOptions({ connectors: [ETH] });
  const A = Participant('A', { c: Contract, xs: Array(UInt, 12), d: BytesDyn });
  const E = Events({ Called: [Bool] });
  init();
  A.only(() => {
    const [c, xs, d] = declassify([interact.c, interact.xs, interact.d]);
  });
  A.publish(c, xs, d).pay(12);
  const r = remote(c, { f: Fun([UInt], UInt) });
  if (xs[0] > 5) { const [ok, _] = Contract.rawCall(c).pay(1)(d, 50000); E.Called(ok); }
  if (xs[1] > 5) { const [ok, _] = Contract.rawCall(c).pay(1)(d, 50000); E.Called(ok); }
  if (xs[2] > 5) { const [ok, _] = Contract.rawCall(c).pay(1)(d, 50000); E.Called(ok); }
  if (xs[3] > 5) { const [ok, _] = Contract.rawCall(c).pay(1)(d, 50000); E.Called(ok); }
  if (xs[4] > 5) { const [ok, _] = Contract.rawCall(c).pay(1)(d, 50000); E.Called(ok); }
  if (xs[5] > 5) { const [ok, _] = Contract.rawCall(c).pay(1)(d, 50000); E.Called(ok); }
  if (xs[6] > 5) { const [ok, _] = Contract.rawCall(c).pay(1)(d, 50000); E.Called(ok); }
  if (xs[7] > 5) { const [ok, _] = Contract.rawCall(c).pay(1)(d, 50000); E.Called(ok); }
  if (xs[8] > 5) { const y = r.f.pay(1)(xs[8]); void y; }
  if (xs[9] > 5) { const y = r.f.pay(1)(xs[9]); void y; }
  if (xs[10] > 5) { const y = r.f.pay(1)(xs[10]); void y; }
  if (xs[11] > 5) { const y = r.f.pay(1)(xs[11]); void y; }
  transfer(balance()).to(A);
  commit();
});
