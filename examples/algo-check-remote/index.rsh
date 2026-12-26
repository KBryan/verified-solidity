'reach 0.1';

const Pair = Tuple(UInt, Bool);
const Item = Data({ E: Null, F: Bool, G: Tuple(UInt, Maybe(Bool)) });
const Recs = Array(Tuple(Maybe(Bool), UInt), 3);
const Rec = Object({ a: Bool, b: Struct([['c', UInt], ['d', Bool]]) });

// The contract to call, and the first bytes of its answer: it answers with as
// many of them as the last argument says.
const Call = [Contract, Bytes(48), UInt];

export const main = Reach.App(() => {
  setOptions({ connectors: [ALGO] });
  const A = Participant('Admin', {});
  const Ops = API('Ops', {
    bool: Fun(Call, Tuple(UInt, UInt, Bool)),
    bools: Fun(Call, Array(Bool, 5)),
    bytes: Fun(Call, Bytes(12)),
    item: Fun(Call, Tuple(UInt, Item)),
    none: Fun(Call, UInt),
    pair: Fun(Call, Tuple(UInt, UInt, Pair, Digest)),
    rec: Fun(Call, Rec),
    recs: Fun(Call, Recs),
  });
  init();
  A.publish();
  const ask = (T, c, d, n) => remote(c, { f: Fun([Bytes(48), UInt], T) }).f(d, n);
  const [n] = parallelReduce([0])
    .invariant(balance() == 0)
    .while(n < 1000)
    .api_(Ops.bool, (c, d, l) => [0, (k) => {
      const r = ask(Bool, c, d, l);
      k([r ? 1 : 2, r == true ? 1 : 2, r]);
      return [0];
    }])
    .api_(Ops.bools, (c, d, l) => [0, (k) => { k(ask(Array(Bool, 5), c, d, l)); return [0]; }])
    .api_(Ops.bytes, (c, d, l) => [0, (k) => { k(ask(Bytes(12), c, d, l)); return [0]; }])
    .api_(Ops.item, (c, d, l) => [0, (k) => {
      const r = ask(Item, c, d, l);
      k([r.match({
        E: () => 0,
        F: (b) => b ? 1 : 2,
        G: ([u, m]) => u + m.match({ None: () => 0, Some: (b) => b ? 1 : 2 }),
      }), r]);
      return [0];
    }])
    .api_(Ops.none, (c, d, l) => [0, (k) => { ask(Null, c, d, l); k(1); return [0]; }])
    .api_(Ops.pair, (c, d, l) => [0, (k) => {
      const r = ask(Pair, c, d, l);
      k([r[1] ? 1 : 2, r == [7, true] ? 1 : 2, r, digest(r)]);
      return [0];
    }])
    .api_(Ops.rec, (c, d, l) => [0, (k) => { k(ask(Rec, c, d, l)); return [0]; }])
    .api_(Ops.recs, (c, d, l) => [0, (k) => { k(ask(Recs, c, d, l)); return [0]; }]);
  commit();
  exit();
});
