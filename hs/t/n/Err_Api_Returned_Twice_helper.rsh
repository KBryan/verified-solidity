'reach 0.1';
// A function that calls `k`, followed by another call of `k`, in a case of
// `parallelReduce`.
export const main = Reach.App(() => {
  const A = Participant('A', {});
  const U = API('U', { f: Fun([UInt], UInt) });
  init();
  A.publish();
  const answer = (k, y) => { k(y); };
  const [n] = parallelReduce([0])
    .invariant(balance() == 0)
    .while(n < 10)
    .api(U.f, (x, k) => {
      answer(k, x);
      k(n);
      return [n + 1];
    });
  commit();
  exit();
});
