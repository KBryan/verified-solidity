'reach 0.1';

// The inner loop does not write m, but the outer one does, so what was known of
// m before both is not known in the inner one. Nothing writes n.
export const main = Reach.App(() => {
  setOptions({ connectors: [ETH] });
  const A = Participant('A', { x: UInt });
  init();
  A.only(() => { const x = declassify(interact.x); });
  A.publish(x);
  const m = new Map(UInt);
  const n = new Map(UInt);
  m[A] = 5;
  n[A] = 7;
  const get = (mm) => fromSome(mm[A], 0);
  var i = 0;
  invariant(balance() == 0);
  while (i < 3) {
    commit(); A.publish();
    var j = 0;
    invariant(balance() == 0);
    while (j < 3) {
      commit(); A.publish();
      assert(get(n) == 7, "nothing writes n");
      assert(get(m) == 5, "the outer loop writes m");
      j = j + 1;
      continue;
    }
    m[A] = 6;
    i = i + 1;
    continue;
  }
  assert(get(n) == 7, "nothing writes n, also after");
  assert(get(m) == 5, "m is the same after both");
  commit();
});
