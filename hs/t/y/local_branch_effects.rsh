'reach 0.1';

// Branches that only write maps and emit events stay local: the code after
// them is compiled once. The asserts check that the verifier sees each write
// on its own path only, and that reads after a branch see its writes.
export const main = Reach.App(() => {
  const A = Participant('A', {
    k: UInt,
    c1: Bool,
    c2: Bool,
    c3: Bool,
    d: Maybe(UInt),
  });
  const E = Events({ Hit: [UInt] });
  init();
  A.only(() => {
    const k = declassify(interact.k);
    const [c1, c2, c3] = declassify([interact.c1, interact.c2, interact.c3]);
    const d = declassify(interact.d);
  });
  A.publish(k, c1, c2, c3, d);
  const m = new Map(UInt, UInt);
  const n = new Map(UInt, UInt);
  m[k] = 10;
  n[k] = 20;

  // A write in the `then` branch only.
  const a = fromSome(m[k], 0);
  if (c1) {
    m[k] = a + 1;
    E.Hit(1);
  }
  const b = fromSome(m[k], 0);
  assert(b == (c1 ? 11 : 10));

  // Different maps written in each branch.
  if (c2) {
    m[k] = b + 2;
    E.Hit(2);
  } else {
    n[k] = 7;
    E.Hit(3);
  }
  const c = fromSome(m[k], 0);
  assert(c == (c2 ? b + 2 : b));
  assert(fromSome(n[k], 0) == (c2 ? 20 : 7));

  // Both branches write the same key.
  if (c3) {
    m[k] = 1;
  } else {
    m[k] = 2;
  }
  assert(fromSome(m[k], 0) == (c3 ? 1 : 2));

  // A switch, and a delete.
  switch (d) {
    case None: {
      delete m[k];
      E.Hit(4);
    }
    case Some: {
      n[k] = d;
    }
  }
  assert(isNone(m[k]) == isNone(d));
  assert(fromSome(n[k], 0) == (isSome(d) ? fromSome(d, 0) : (c2 ? 20 : 7)));
  commit();
  exit();
});
