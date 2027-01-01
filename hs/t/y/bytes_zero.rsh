'reach 0.1';
// These mention `Bytes(0)`, but the contract needs no value of that type.
export const main = Reach.App(() => {
  setOptions({ connectors: [ETH] });
  const A = Participant('A', {
    x: UInt,
    none: Array(Bytes(0), 0),
    log: Fun([Bytes(0)], Null),
  });
  const V = View('V', { f: BytesDyn });
  init();
  A.only(() => { const [x, none] = declassify([interact.x, interact.none]); });
  A.publish(x, none);
  V.f.set(BytesDyn(''));
  commit();
  A.interact.log('');
  A.publish();
  commit();
});
