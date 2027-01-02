'reach 0.1';

// `s + 32` overflows, so the slice is out of bounds. That it does must not be
// taken to be impossible: then anything would be proved after it.
export const main = Reach.App(() => {
  setOptions({ connectors: [ETH], verifyArithmetic: true });
  const A = Participant('A', { b: BytesDyn, s: UInt });
  const V = View({ z: Bytes(32) });
  init();
  A.only(() => {
    const b = declassify(interact.b);
    const s = declassify(interact.s);
  });
  A.publish(b, s).check(() => {
    check(BytesDyn.length(b) >= 32, 'b is long enough');
    check(s > UInt.max - 10, 's is huge');
  });
  const z = BytesDyn.slice(b, s, 32);
  V.z.set(z);
  commit();
  A.publish();
  commit();
  exit();
});
