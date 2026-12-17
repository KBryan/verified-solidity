'reach 0.1';

// A read after a local `if` must see the branch's write. If the optimizer
// reused the read from before the branch, this assert would be proved.
export const main = Reach.App(() => {
  const A = Participant('A', { k: UInt, c: Bool });
  const E = Events({ Hit: [UInt] });
  init();
  A.only(() => {
    const k = declassify(interact.k);
    const c = declassify(interact.c);
  });
  A.publish(k, c);
  const m = new Map(UInt, UInt);
  m[k] = 10;
  const a = fromSome(m[k], 0);
  if (c) {
    m[k] = 11;
    E.Hit(1);
  }
  const b = fromSome(m[k], 0);
  assert(b == a);
  commit();
  exit();
});
