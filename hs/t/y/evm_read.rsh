'reach 0.1';

export const main = Reach.App(() => {
  setOptions({ connectors: [ETH] });
  const A = Participant('A', {
    n: UInt,
    b: Bytes(32),
    see: Fun([UInt, Bool, Digest], Null),
  });
  init();
  const word = Contract.evmRead({ address: 4, takes: [UInt], gives: UInt, example: [[UInt.max], UInt.max] });
  // One declaration for two types: the constructor tries both.
  const same = (T) => Contract.evmRead({
    address: 4,
    takes: [Bytes(32)],
    gives: T,
    example: [['12345678901234567890123456789012']],
  });
  const sameBytes = same(Bytes(32));
  const sameDigest = same(Digest);
  A.only(() => { const [n, b] = declassify([interact.n, interact.b]); });
  A.publish(n, b);
  const v = word(n);
  const isSame = sameBytes(b) == b;
  const d = sameDigest(b);
  commit();
  A.only(() => { interact.see(v, isSame, d); });
  A.publish();
  commit();
  exit();
});
