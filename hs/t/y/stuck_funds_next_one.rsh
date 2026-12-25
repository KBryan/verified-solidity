"reach 0.1";
// expect: no warning. Only the last to join can act, but after a while someone else can join.
export const main = Reach.App(() => {
  setOptions({ connectors: [ETH] });
  const A = Participant("A", {  });
  const U = API("U", { join: Fun([UInt, UInt], Null), out: Fun([], Null) });
  const B = ParticipantClass("B", {});
  init();
  A.publish();
  var t = 0;
  invariant(balance() == t);
  while (true) {
    commit();
    const [[n, end], k] = call(U.join)
      .check((n, end) => { check(n <= UInt.max - t && end <= UInt.max); })
      .pay((n, _) => n);
    k(null);
    const w = this;
    const u = t + n;
    commit();
    fork()
      .api_(U.out, () => {
        check(this == w);
        return [(j) => {
          transfer(u).to(w);
          j(null);
          t = 0;
          continue;
        }];
      })
      .timeout(absoluteTime(end), () => {
        B.publish();
        t = u;
        continue;
      });
  }
  commit();
});
