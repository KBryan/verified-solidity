'reach 0.1';

// Arithmetic whose operands' ranges are known at compile time is proved
// without the solver. This claim is one past what its ranges allow, so it
// must still fail verification; t/y/sol_only_ranges.rsh has it within its
// bounds.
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
  // (UInt256.max / 2 + 1) * 2 overflows.
  const half = UInt256.max / UInt256(2) + UInt256(1);
  const c = Array.range(3).map((i) => half * UInt256(i));
  const h = digest(c);
  commit();

  A.only(() => {
    interact.show(h);
  });

  exit();
});
