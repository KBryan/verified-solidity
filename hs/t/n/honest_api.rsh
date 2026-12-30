'reach 0.1';
// Whoever calls an API need not be who called it before. Nobody called it in
// time here, and the next caller did not check q. The same with a class, whose
// members run all of its code, is in t/y/honest_callers.rsh.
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
      .api(F.f, (x) => { assume(q < 5); }, (x) => 0,
        (x, k) => { k(null); [q, n] = [q, n + 1]; continue; })
      .timeout(absoluteTime(1000), () => {
        A.publish();
        commit();
        const [[y], k2] = call(F.f).assume((y) => { assert(q < 6, "q is small"); });
        k2(null);
        [q, n] = [q, n + 1];
        continue;
      });
  }
  commit();
});
