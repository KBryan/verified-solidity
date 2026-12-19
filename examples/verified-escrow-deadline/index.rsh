'reach 0.1';

// Escrow with a deadline. The Seller deploys with a price and a window, a
// Buyer deposits the price, and then either the Buyer releases the funds
// before the deadline, or anyone returns them to the Buyer after it.
export const main = Reach.App(() => {
  setOptions({ connectors: [ETH] });
  const Seller = Participant('Seller', {
    price: UInt,
    window: UInt,
    ready: Fun([Contract], Null),
  });
  const Buyer = API('Buyer', {
    deposit: Fun([], UInt),
    release: Fun([], Null),
  });
  const Anyone = API('Anyone', {
    refund: Fun([], Null),
  });
  const Escrow = View('Escrow', { price: UInt, deadline: UInt });
  init();

  Seller.only(() => {
    const price = declassify(interact.price);
    const window = declassify(interact.window);
  });
  Seller.publish(price, window)
    .check(() => {
      check(price > 0, "price must be positive");
      check(window <= UInt.max, "window fits in a UInt");
    });
  Escrow.price.set(price);
  Seller.interact.ready(getContract());
  commit();

  const [[], kDeposit] = call(Buyer.deposit).pay(() => price);
  const buyer = this;
  enforce(thisConsensusSecs() <= UInt.max - window, "deadline overflows");
  const deadline = thisConsensusSecs() + window;
  Escrow.deadline.set(deadline);
  kDeposit(deadline);
  commit();

  try {
    const [[], kRelease] =
      call(Buyer.release)
        .check(() => check(this == buyer, "only the buyer"))
        .throwTimeout(absoluteSecs(deadline), null);
    assert(this == buyer, "only the buyer releases");
    transfer(price).to(Seller);
    kRelease(null);
  } catch (_) {
    const [[], kRefund] = call(Anyone.refund);
    transfer(price).to(buyer);
    kRefund(null);
  }
  commit();
  exit();
});
