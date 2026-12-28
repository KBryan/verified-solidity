'reach 0.1';

// Every read and write of an array here is valid only where `i < 3`.
export const main = Reach.App(() => {
  setOptions({ connectors: [ETH, ALGO] });
  const A = Participant('Admin', {});
  const Pair = Tuple(UInt, UInt);
  const Three = Array(UInt, 3);
  const Ops = API('Ops', {
    one: Fun([UInt], UInt),
    pair: Fun([UInt], Pair),
    nested: Fun([UInt, UInt], Pair),
    mapped: Fun([UInt], Three),
    changed: Fun([UInt], Three),
    also: Fun([UInt], Tuple(Bool, Bool)),
  });
  init();
  A.publish();
  const a = array(UInt, [10, 20, 30]);
  const twice = (i) => { const x = a[i]; return [x, x]; };
  const [n] = parallelReduce([0])
    .invariant(balance() == 0)
    .while(n < 1000)
    .api_(Ops.one, (i) => [0, (k) => { k(i < 3 ? a[i] : 7); return [0]; }])
    .api_(Ops.pair, (i) => [0, (k) => { k(i < 3 ? twice(i) : [7, 7]); return [0]; }])
    .api_(Ops.nested, (i, j) => [0, (k) => { k(i < 3 ? (j < 5 ? twice(i) : [1, 1]) : [7, 7]); return [0]; }])
    .api_(Ops.mapped, (i) => [0, (k) => { k(i < 3 ? a.map((_) => a[i]) : a); return [0]; }])
    .api_(Ops.changed, (i) => [0, (k) => { k(i < 3 ? a.set(i, 5) : a); return [0]; }])
    .api_(Ops.also, (i) => [0, (k) => { const b = i < 3 && a[i] > 15; k([b, b]); return [0]; }]);
  commit();
  exit();
});
