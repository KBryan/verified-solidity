'reach 0.1';

// Each addition of UInt256s calls a subroutine of the contract
const add5 = (a, b) => a + b + b + b + b + b;
const sum = (xs) => xs.reduce(UInt256(0), add5);

export const main = Reach.App(() => {
  setOptions({ connectors: [ALGO] });
  const A = Participant('Admin', {});
  const Ops = API('Ops', {
    small: Fun([Array(UInt256, 2)], UInt256),
    five: Fun([Array(UInt256, 5)], UInt256),
    long: Fun([Array(UInt256, 24)], UInt256),
    nested: Fun([Array(Array(UInt256, 4), 5)], UInt256),
  });
  init();
  A.publish();
  const [n] = parallelReduce([0])
    .invariant(balance() == 0)
    .while(n < 1000)
    .api_(Ops.small, (xs) => [0, (k) => { k(sum(xs)); return [0]; }])
    .api_(Ops.five, (xs) => [0, (k) => { k(sum(xs)); return [0]; }])
    .api_(Ops.long, (xs) => [0, (k) => { k(sum(xs)); return [0]; }])
    .api_(Ops.nested, (xss) => [0, (k) => { k(xss.reduce(UInt256(0), (a, xs) => a + sum(xs))); return [0]; }]);
  commit();
  exit();
});
