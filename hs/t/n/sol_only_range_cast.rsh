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
  // 2^64 does not fit a UInt on every connector.
  const d = Array.range(2).map((i) => UInt(UInt256(i) + UInt256(18446744073709551615)));
  const h = digest(d);
  commit();

  A.only(() => {
    interact.show(h);
  });

  exit();
});
