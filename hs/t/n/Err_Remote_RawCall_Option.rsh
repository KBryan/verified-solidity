'reach 0.1';
export const main = Reach.App(() => {
  setOptions({ connectors: [ETH] });
  const A = Participant('A', { c: Contract });
  init();

  A.only(() => {
    const c = declassify(interact.c);
  });
  A.publish(c);
  const [ok, ret] = Contract.rawCall(c).bill(5)(BytesDyn(''), 1000);
  commit();

  exit();
});
