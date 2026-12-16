'reach 0.1';

// One-shot escrow. The Seller deploys with a price, a Buyer deposits
// exactly that price, and then the Buyer either releases the funds to the
// Seller or takes a refund.
export const main = Reach.App(() => {
  setOptions({ connectors: [ETH] });
  const Seller = Participant('Seller', {
    price: UInt,
    ready: Fun([], Null),
  });
  const Buyer = API('Buyer', {
    deposit: Fun([], Null),
    settle: Fun([Bool], Null),
  });
  init();

  Seller.only(() => {
    const price = declassify(interact.price);
  });
  Seller.publish(price);
  Seller.interact.ready();
  commit();

  const [[], k1] = call(Buyer.deposit).pay(() => price);
  const buyer = this;
  k1(null);
  commit();

  const [[release], k2] = call(Buyer.settle)
    .assume((_) => check(this == buyer, "only the buyer"));
  check(this == buyer, "only the buyer");
  if (release) {
    transfer(price).to(Seller);
  } else {
    transfer(price).to(buyer);
  }
  k2(null);
  commit();
  exit();
});
