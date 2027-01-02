'reach 0.1';
// Each path calls the API's return function once: in both branches of an
// `if`, in each case of a `switch`, or in a function.
export const main = Reach.App(() => {
  const A = Participant('A', {});
  const U = API('U', {
    withdraw: Fun([UInt], Bool),
    f: Fun([UInt], UInt),
    g: Fun([Maybe(UInt)], UInt),
  });
  init();
  A.publish();
  commit();
  const [[x], k] = call(U.withdraw);
  if (x > 100) {
    k(false);
  } else {
    k(true);
  }
  commit();
  A.publish();
  const answer = (kk, y) => { kk(y); };
  const [n] = parallelReduce([0])
    .invariant(balance() == 0)
    .while(n < 10)
    .api(U.f, (y, kf) => {
      answer(kf, y);
      return [n + 1];
    })
    .api(U.g, (m, kg) => {
      switch (m) {
        case None: { kg(0); }
        case Some: { kg(m); }
      }
      return [n + 1];
    });
  commit();
  exit();
});
