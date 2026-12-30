'reach 0.1';
// Who counts as the same sender: a member of a class does, and whoever calls an
// API next does not.

// Each member of a class runs all of its code, so it did check before.
export const member = Reach.App(() => {
  setOptions({ verifyArithmetic: true, connectors: [ETH] });
  const A = Participant('Alice', { p: UInt });
  const C = ParticipantClass('Carol', { x: UInt });
  init();
  A.only(() => { const p = declassify(interact.p); });
  A.publish(p);
  commit();
  C.only(() => { const x = declassify(interact.x); assume(x <= 100); assume(p == 1); });
  A.publish();
  commit();
  C.only(() => { const y = x + 1; assume(p == 1); });
  C.publish(y);
  require(p == 1, "p is 1");
  commit();
});

// Two callers of an API who check the same. The second check is not dropped.
export const callers = Reach.App(() => {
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
      .api(F.f, (x) => { check(q == 1, "first"); }, (x) => 0,
        (x, k) => { k(null); [q, n] = [q, n + 1]; continue; })
      .timeout(absoluteTime(1000), () => {
        A.publish();
        commit();
        const [[y], k2] = call(F.f).check((y) => { check(q == 1, "second"); });
        k2(null);
        [q, n] = [q, n + 1];
        continue;
      });
  }
  commit();
});
