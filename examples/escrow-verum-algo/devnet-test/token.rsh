'reach 0.1';

// For test.mjs: the escrow with a non-network token, and a Map, whose box
// the depositor pays for with a payment that the program does not mention.
export const main = Reach.App(() => {
  setOptions({ connectors: [ALGO], verifyArithmetic: true });
  const Seller = Participant('Seller', {
    tok: Token,
    price: UInt,
    ready: Fun([], Null),
  });
  const Buyer = API('Buyer', {
    deposit: Fun([], Null),
    settle: Fun([], Null),
  });
  init();

  Seller.only(() => {
    const tok = declassify(interact.tok);
    const price = declassify(interact.price);
  });
  Seller.publish(tok, price);
  const paid = new Map(UInt);
  Seller.interact.ready();
  commit();

  const [[], k1] = call(Buyer.deposit).pay(() => [0, [price, tok]]);
  const buyer = this;
  paid[buyer] = price;
  k1(null);
  commit();

  const [[], k2] = call(Buyer.settle);
  delete paid[buyer];
  transfer(price, tok).to(Seller);
  k2(null);
  commit();
  exit();
});
