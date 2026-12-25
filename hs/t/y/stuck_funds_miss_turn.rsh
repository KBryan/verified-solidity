"reach 0.1";
// expect: no warning. A known limit: only `leader` can act, but the loop changes who that is.
export const main = Reach.App(() => {
  setOptions({ connectors: [ETH] });
  const A = Participant("A", {});
  const U = API("U", { join: Fun([UInt], Null), out: Fun([], Null) });
  init();
  A.publish();
  var [t, leader] = [0, A];
  invariant(balance() == t);
  while (true) {
    commit();
    const [[n], k] = call(U.join)
      .check((n) => { check(n <= UInt.max - t); })
      .pay((n) => n);
    k(null);
    const w = this;
    const u = t + n;
    commit();
    const [[], j] = call(U.out)
      .check(() => { check(this == leader); });
    transfer(u).to(leader);
    j(null);
    [t, leader] = [0, w];
    continue;
  }
  commit();
});
