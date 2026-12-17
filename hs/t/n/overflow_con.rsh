'reach 0.1';

// x + 1 overflows exactly when x == UInt.max, which the generic connector
// cannot rule out: it knows only that UInt.max >= 2^64 - 1.

export const main = Reach.App(
  { verifyArithmetic: true },
  [Participant('A', { get: Fun([], UInt),
           put: Fun([UInt], Null) })],
  (A) => {
    A.only(() => {
      const x = declassify(interact.get());
      assume(x <= 18446744073709551615);
    });
    A.publish(x);
    require(x <= 18446744073709551615);
    const y = x + 1;
    commit();

    A.only(() => {
      interact.put(y);
    });

    exit();
  });
