'reach 0.1';
// expect: no warning
// Some places in this program cannot be reached, and none is a mistake: what
// follows `while (true)`, the body of `while (false)`, a branch that these
// values rule out, and the other cases of a `fork`.
export const main = Reach.App(() => {
  setOptions({ connectors: [ETH] });
  const A = Participant('A', { x: UInt });
  const P = API('P', { a: Fun([UInt], Null), b: Fun([UInt], Null), c: Fun([UInt], Null) });
  init();
  A.only(() => {
    const x = declassify(interact.x);
    check(x < 5, "small");
  });
  A.publish(x);
  check(x < 5, "small");
  if (x > 9) {
    commit();
    A.publish();
    commit();
    exit();
  }
  var i = x;
  invariant(balance() == 0 && i < 5);
  while (false) {
    commit();
    A.publish();
    i = 0;
    continue;
  }
  const n = parallelReduce(x)
    .invariant(balance() == 0)
    .while(true)
    .api_(P.a, (m) => {
      check(m > 1, "a");
      return [0, (k) => { k(null); return m; }];
    })
    .api_(P.b, (m) => {
      check(m > 2, "b");
      return [0, (k) => { k(null); return m; }];
    })
    .api_(P.c, (m) => {
      check(m > 3, "c");
      return [0, (k) => { k(null); return m; }];
    });
  commit();
});
