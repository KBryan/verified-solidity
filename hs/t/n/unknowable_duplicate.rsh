'reach 0.1';

// As verum_unknowable_duplicate.verum: `_b` is the value that is published.
export const main = Reach.App(() => {
  setOptions({ connectors: [ETH] });
  const A = Participant('A', { secret: UInt });
  const B = Participant('B', {});
  init();
  A.only(() => {
    const _s = interact.secret;
    const _a = _s % 10;
    const _b = _s % 10;
    const digit = declassify(_a);
  });
  A.publish(digit);
  commit();
  unknowable(B, A(_b));
  B.publish();
  commit();
});
