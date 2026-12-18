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
  // x % 257 may be 256.
  const e = Bytes.fromUInt(x % 257, 1);
  const h = digest(e);
  commit();

  A.only(() => {
    interact.show(h);
  });

  exit();
});
