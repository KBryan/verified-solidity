'reach 0.1';
// Verum lowering target: arithmetic verification is on, so an unchecked
// product of two published values fails to verify.
export const main = Reach.App(() => {
  setOptions({ verifyArithmetic: true });
  setOptions({ connectors: [ETH] });
  const A = Participant("A", { a: UInt, b: UInt });
  init();
  A.only(() => { const [a, b] = declassify([interact.a, interact.b]); });
  A.publish(a, b);
  const c = (a * b);
  commit();
  exit();
});
