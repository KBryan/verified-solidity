'reach 0.1';

const Item = Data({ E: Null, F: Bool, G: Tuple(UInt, Maybe(Bool)) });

export const main = Reach.App(() => {
  setOptions({ connectors: [ALGO] });
  const A = Participant('Admin', {});
  const Ops = API('Ops', {
    bools: Fun([Array(Bool, 40)], UInt),
    item: Fun([Item], UInt),
    many: Fun([UInt, UInt, UInt, UInt, UInt, UInt, UInt, UInt, UInt, UInt, UInt, UInt, UInt, UInt, UInt, Bool], UInt),
    pair: Fun([Tuple(UInt, Bool)], UInt),
    recs: Fun([Array(Tuple(Maybe(Bool), UInt), 3)], UInt),
    top: Fun([Bool], UInt),
    two: Fun([Tuple(UInt, UInt), UInt], UInt),
  });
  const V = View('V', { see: Fun([Tuple(UInt, Bool)], UInt) });
  init();
  A.publish();
  const [n] = parallelReduce([0])
    .define(() => { V.see.set((x) => x[1] ? 1 : 2); })
    .invariant(balance() == 0)
    .while(n < 1000)
    .api_(Ops.bools, (x) => [0, (k) => { k(x[39] ? 1 : 2); return [0]; }])
    .api_(Ops.item, (x) => [0, (k) => {
      k(x.match({
        E: () => 0,
        F: (b) => b ? 1 : 2,
        G: ([u, m]) => u + m.match({ None: () => 0, Some: (b) => b ? 1 : 2 }),
      }));
      return [0];
    }])
    .api_(Ops.many, (a, b, c, d, e, f, g, h, i, j, l, m, o, p, q, r) => [0, (k) => {
      k(r ? q : a);
      return [0];
    }])
    .api_(Ops.pair, (x) => [0, (k) => { k(x[1] ? 1 : 2); return [0]; }])
    .api_(Ops.recs, (x) => [0, (k) => { k(x[2][1]); return [0]; }])
    .api_(Ops.top, (x) => [0, (k) => { k(x ? 1 : 2); return [0]; }])
    .api_(Ops.two, (x, y) => [0, (k) => { k(y); return [0]; }]);
  commit();
  exit();
});
