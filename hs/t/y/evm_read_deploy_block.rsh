'reach 0.1';

// Examples of `Contract.evmRead` with values of the block that deploys.
export const main = Reach.App(() => {
  setOptions({ connectors: [ETH] });
  const A = Participant('A', { n: UInt, see: Fun([Digest, Digest, UInt, Bool], Null) });
  init();
  const root = Contract.evmRead({
    address: 0x000F3df6D732807Ef1319fB7B8bB8522d0Beac02, takes: [UInt], gives: Digest,
    example: [['block.timestamp']],
  });
  const hash = Contract.evmRead({
    address: 0x0000F90827F1C53a10cb7A02335B175320002935, takes: [UInt], gives: Digest,
    example: [['block.number - 1'], 'blockhash(block.number - 1)'],
  });
  // Text of 15 bytes, as before
  const text = Contract.evmRead({
    address: 2, takes: [Bytes(15)], gives: UInt, example: [['block.timestamp']],
  });
  // `Maybe(Digest).Some` would take a Digest, and text is not one.
  const perhaps = Contract.evmRead({
    address: 4, takes: [UInt], gives: Maybe(Digest),
    example: [['block.number - 1'], Maybe(Bytes(27)).Some('blockhash(block.number - 1)')],
  });
  A.only(() => { const n = declassify(interact.n); });
  A.publish(n);
  const [r, h, t] = [root(n), hash(n), text('block.timestamp')];
  const isThere = isSome(perhaps(n));
  commit();
  A.only(() => { interact.see(r, h, t, isThere); });
  A.publish();
  commit();
  exit();
});
