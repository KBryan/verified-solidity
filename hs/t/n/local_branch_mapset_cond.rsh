'reach 0.1';

// A map write inside a local `if` happens only when the condition holds.
// If the verifier applied it on every path, this assert would be proved.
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
  if (c) {
    m[k] = 11;
    E.Hit(1);
  }
  assert(fromSome(m[k], 0) == 11);
  commit();
  exit();
});
