'reach 0.1';
// As in honest_api.rsh, but the optimizer alone could decide both claims from
// what the earlier caller checked. It must not.
export const main = Reach.App(() => {
  setOptions({ connectors: [ETH] });
  const A = Participant('Alice', { p: UInt });
  const F = API('F', { f: Fun([UInt], Null) });
  init();
  A.only(() => { const p = declassify(interact.p); });
  A.publish(p);
  commit();
  A.publish();
  var [q, n] = [p, 0];
  invariant(balance() == 0);
  while (n < 3) {
    commit();
    fork()
      .api(F.f, (x) => { assume(q == 1); }, (x) => 0,
        (x, k) => { k(null); [q, n] = [q, n + 1]; continue; })
      .timeout(absoluteTime(1000), () => {
        A.publish();
        commit();
        const [[y], k2] = call(F.f).assume((y) => {
          assert(q < 6, "q is small");
          assert(q == 1, "q is 1");
        });
        k2(null);
        [q, n] = [q, n + 1];
        continue;
      });
  }
  commit();
});
