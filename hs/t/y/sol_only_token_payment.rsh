'reach 0.1';
'use strict';

// The verifier assumes that a payment of a non-network token does not
// overflow the balance of it. The report lists each one, by the token's name,
// but no payment of the network token, and no payment of a literal 0.
export const main = Reach.App(() => {
  setOptions({ connectors: [ETH] });
  const A = Participant('A', {
    gold: Token,
    iron: Token,
    ctc: Contract,
    amt: UInt,
  });
  init();

  A.only(() => {
    const [gold, iron, ctc, amt] = declassify([
      interact.gold, interact.iron, interact.ctc, interact.amt]);
    assume(gold != iron);
  });
  A.publish(gold, iron, ctc, amt);
  require(gold != iron);
  commit();

  // One entry for each token, and none for the network token.
  A.pay([amt, [amt, gold], [amt, iron]]);
  commit();

  // No entry.
  A.pay([amt, [0, gold]]);

  // A bill and `withBill` also bring tokens in.
  const r = remote(ctc, { f: Fun([], Null), g: Fun([], Null) });
  r.f.bill([0, [3, gold]])();
  const [_, [ironGot], _] = r.g.withBill([iron])();
  enforce(ironGot > 0);

  transfer([balance(), [balance(gold), gold], [balance(iron), iron]]).to(A);
  commit();
  exit();
});
