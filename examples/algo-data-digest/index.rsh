'reach 0.1';

const Item = Data({ Empty: Null, Potion: UInt, Sword: Tuple(UInt, Digest) });
const Deep = Data({ A: Maybe(UInt), B: Array(Item, 2), C: Tuple(Bool, Maybe(UInt)), D: Null });
const Rec = Struct([['n', UInt], ['i', Item], ['j', Maybe(UInt)], ['b', Bytes(3)]]);

export const main = Reach.App(() => {
  setOptions({ connectors: [ALGO] });
  const A = Participant('Admin', {});
  const Ops = API('Ops', {
    item: Fun([Item], Digest),
    deep: Fun([Deep], Digest),
    rec: Fun([Rec, UInt], Digest),
    arr: Fun([Array(Item, 3)], Digest),
    same: Fun([Item, Item], Bool),
    plain: Fun([Tuple(UInt, Bytes(3))], Digest),
    put: Fun([Item, UInt], Null),
    get: Fun([Item], UInt),
  });
  init();
  A.publish();
  const m = new Map(Item, UInt);
  const [n] = parallelReduce([0])
    .invariant(balance() == 0)
    .while(n < 1000)
    .api_(Ops.item, (x) => [0, (k) => { k(digest(x)); return [0]; }])
    .api_(Ops.deep, (x) => [0, (k) => { k(digest(x)); return [0]; }])
    .api_(Ops.rec, (x, y) => [0, (k) => { k(digest(x, y)); return [0]; }])
    .api_(Ops.arr, (x) => [0, (k) => { k(digest(x)); return [0]; }])
    .api_(Ops.same, (x, y) => [0, (k) => { k(x == y); return [0]; }])
    .api_(Ops.plain, (x) => [0, (k) => { k(digest(x)); return [0]; }])
    .api_(Ops.put, (x, y) => [0, (k) => { m[x] = y; k(null); return [0]; }])
    .api_(Ops.get, (x) => [0, (k) => { k(fromMaybe(m[x], () => 0, (v) => v)); return [0]; }]);
  commit();
  exit();
});
