'reach 0.1';
// One declaration that is used for two types. The constructor must run the
// example for each.
export const main = Reach.App(() => {
  setOptions({ connectors: [ETH] });
  const A = Participant('A', { b: Bytes(32) });
  init();
  const same = (T) => Contract.evmRead({
    address: 0xc0de,
    takes: [Bytes(32)],
    gives: T,
    example: [['12345678901234567890123456789012']],
  });
  const sameBytes = same(Bytes(32));
  const sameDigest = same(Digest);
  A.only(() => { const b = declassify(interact.b); });
  A.publish(b);
  enforce(sameBytes(b) == b);
  const d = sameDigest(b);
  enforce(d == d);
  commit();
  exit();
});
