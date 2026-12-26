'reach 0.1';

const Item = Data({ Empty: Null, Potion: UInt, Sword: Object({ power: UInt, by: Address }), Seal: Digest });
const Deep = Data({ A: Maybe(UInt), B: Array(Item, 2), C: Tuple(Bool, Digest), D: Bytes(40) });
const Rec = Struct([['n', UInt], ['i', Item], ['u', Null]]);

export const main = Reach.App(() => {
  const A = Participant('Admin', {});
  const Ops = API('Ops', {
    item: Fun([Item], Digest),
    deep: Fun([Deep], Digest),
    rec: Fun([Rec, UInt], Digest),
    arr: Fun([Array(Item, 3)], Digest),
    same: Fun([Item, Item], Bool),
    nil: Fun([Null], Digest),
    plain: Fun([Tuple(UInt, Address)], Digest),
    put: Fun([Item, UInt], Null),
    get: Fun([Item], UInt),
    putNil: Fun([Null, UInt], Null),
    getNil: Fun([Null], UInt),
  });
  setOptions({ connectors: [ETH] });
  init();
  A.publish();
  const m = new Map(Item, UInt);
  const mn = new Map(Null, UInt);
  const [n] = parallelReduce([0])
    .invariant(balance() == 0)
    .while(n < 1000)
    .api_(Ops.item, (x) => [0, (k) => { k(digest(x)); return [0]; }])
    .api_(Ops.deep, (x) => [0, (k) => { k(digest(x)); return [0]; }])
    .api_(Ops.rec, (x, y) => [0, (k) => { k(digest(x, y)); return [0]; }])
    .api_(Ops.arr, (x) => [0, (k) => { k(digest(x)); return [0]; }])
    .api_(Ops.same, (x, y) => [0, (k) => { k(x == y); return [0]; }])
    .api_(Ops.nil, (x) => [0, (k) => { k(digest(x)); return [0]; }])
    .api_(Ops.plain, (x) => [0, (k) => { k(digest(x)); return [0]; }])
    .api_(Ops.put, (x, y) => [0, (k) => { m[x] = y; k(null); return [0]; }])
    .api_(Ops.get, (x) => [0, (k) => { k(fromMaybe(m[x], () => 0, (v) => v)); return [0]; }])
    .api_(Ops.putNil, (x, y) => [0, (k) => { mn[x] = y; k(null); return [0]; }])
    .api_(Ops.getNil, (x) => [0, (k) => { k(fromMaybe(mn[x], () => 0, (v) => v)); return [0]; }]);
  commit();
  exit();
});
