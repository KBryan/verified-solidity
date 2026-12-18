'reach 0.1';

// `Bytes(m).pad(x)` where `x` is longer than 32 bytes and the result has more
// 32-byte chunks than `x`: only `x`'s own chunks are copied.
export const main = Reach.App(() => {
  const A = Participant('A', { x: Bytes(40), z: Bytes(100) });
  const V = View('V', {
    a: Bytes(100),
    b: Bytes(100),
    c: Bytes(130),
  });
  init();
  A.only(() => {
    const x = declassify(interact.x);
    const z = declassify(interact.z);
  });
  A.publish(x, z);
  const a = Bytes(100).pad(x);
  const b = Bytes(100).pad(Bytes(64).pad(x));
  const c = Bytes(130).pad(z);
  V.a.set(a);
  V.b.set(b);
  V.c.set(c);
  commit();
  A.publish();
  commit();
  exit();
});
