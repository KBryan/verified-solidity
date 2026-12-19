'reach 0.1';

// Arithmetic whose operands' ranges are known at compile time is proved
// without the solver. These are the claims of t/n/sol_only_ranges.rsh,
// within their bounds, so verification must pass.
export const main = Reach.App(() => {
  const A = Participant('Alice', {
    x: UInt,
    show: Fun([Digest], Null),
  });

  init();

  A.only(() => {
    const x = declassify(interact.x);
  });
  A.publish(x);
  // A loop index below 256 fits one byte.
  const a = Array.range(256).map((i) => Bytes.fromUInt(i, 1));
  // 256 - 8 * 32 is 0.
  const b = Array.range(32).map((i) => 256 - 8 * (i + 1));
  // (UInt256.max / 2) * 2 fits.
  const half = UInt256.max / UInt256(2);
  const c = Array.range(3).map((i) => half * UInt256(i));
  // 2^64 - 1 fits a UInt on every connector.
  const d = Array.range(2).map((i) => UInt(UInt256(i) + UInt256(18446744073709551614)));
  // x % 256 is below 256.
  const e = Bytes.fromUInt(x % 256, 1);
  // x & 255 is at most 255.
  const f = 255 - (x & 255);
  // Both branches of the choice fit.
  const g = Bytes.fromUInt((x > 5) ? 255 : 254, 1);
  const h = digest(a, b, c, d, e, f, g);
  commit();

  A.only(() => {
    interact.show(h);
  });

  exit();
});
