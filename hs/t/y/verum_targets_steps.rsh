'reach 0.1';
// Verum lowering target: inserted init/commit/exit, two `only` blocks for
// one participant sharing locals, and a loop whose body starts in consensus
// and auto-commits before its first step.
export const main = Reach.App(() => {
  setOptions({ verifyArithmetic: true });
  setOptions({ connectors: [ETH] });
  const A = Participant("A", { n: UInt, see: Fun([UInt], Null) });
  const B = Participant("B", { ok: Fun([], Bool) });
  init();
  A.only(() => { const _n = interact.n; check(_n < 10); });
  A.only(() => { const n = declassify(_n); });
  A.publish(n).check(() => { check(n < 10); });
  commit();
  B.publish();
  var [i, acc] = [0, 0];
  invariant((balance() == 0) && (i <= n) && (acc == i));
  while ((i < n)) {
    const j = (i + 1);
    commit();
    B.only(() => { const ok = declassify(interact.ok()); });
    B.publish(ok);
    [i, acc] = [j, j];
    continue;
  }
  commit();
  each([A], () => { interact.see(acc); });
  exit();
});
