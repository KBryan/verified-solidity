'reach 0.1';
// What an earlier caller of an API claimed about values that its own code
// defined is not known of the next caller.
export const main = Reach.App(() => {
  setOptions({ connectors: [ETH] });
  const A = Participant('Alice', { p: UInt });
  const F = API('F', { f: Fun([UInt], Null) });
  init();
  A.only(() => { const p = declassify(interact.p); });
  A.publish(p);
  commit();
  F.f.only(() => {
    const r = p % 1000;
    const isTwo = p == 2;
    assume(r == 2);
    assume(isTwo);
  });
  A.publish();
  commit();
  const [[y], k] = call(F.f).assume((y) => {
    assert(r < 1000, "r is a remainder");
    assert(r < 6, "r is small");
    assert(isTwo, "p is 2");
  });
  k(null);
  commit();
});
