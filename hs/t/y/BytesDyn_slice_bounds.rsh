'reach 0.1';

// Each of these shows that the slice is within `b`, in its own way.
export const main = Reach.App(() => {
  setOptions({ connectors: [ETH], verifyArithmetic: true });
  const A = Participant('A', { b: BytesDyn, s: UInt });
  const V = View({ x: Bytes(32), y: Bytes(4), z: Bytes(4), w: Bytes(8) });
  init();
  A.only(() => {
    const b = declassify(interact.b);
    const s = declassify(interact.s);
  });
  A.publish(b, s).check(() => {
    check(BytesDyn.length(b) >= 32, 'b is long enough');
    check(s <= BytesDyn.length(b) - 32, 's is not too large');
  });
  V.x.set(BytesDyn.slice(b, s, 32));
  // the first and the last bytes
  V.y.set(BytesDyn.slice(b, 0, 4));
  V.z.set(BytesDyn.slice(b, BytesDyn.length(b) - 4, 4));
  // an offset from another
  V.w.set(BytesDyn.slice(b, s + 24, 8));
  commit();
  A.publish();
  commit();
  exit();
});
