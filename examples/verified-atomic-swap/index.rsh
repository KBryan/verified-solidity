'reach 0.1';
'use strict';

// Two-token atomic swap with a deadline. The Maker deposits `amtA` of
// `tokenA` and names a taker; before the deadline the taker may call
// `Taker_accept`, paying `amtB` of `tokenB`, and the two deposits change
// hands in that one transaction. After the deadline anyone may call
// `Anyone_refund` to return the Maker's deposit.

const Terms = Object({
  tokenA: Token,
  amtA: UInt,
  tokenB: Token,
  amtB: UInt,
  taker: Address,
  // Deadline, in blocks after the Maker's deposit.
  window: UInt,
});

export const main = Reach.App(() => {
  setOptions({ connectors: [ETH], verifyArithmetic: true });
  const Maker = Participant('Maker', {
    terms: Terms,
    deposited: Fun([Contract], Null),
  });
  const Taker = API('Taker', {
    accept: Fun([], Null),
  });
  const Anyone = API('Anyone', {
    refund: Fun([], Null),
  });
  const Swap = View('Swap', {
    deadline: UInt,
  });
  init();

  Maker.only(() => {
    const { tokenA, amtA, tokenB, amtB, taker, window } =
      declassify(interact.terms);
    assume(tokenA != tokenB);
  });
  Maker.publish(tokenA, amtA, tokenB, amtB, taker, window);
  require(tokenA != tokenB);
  commit();

  Maker.pay([ [amtA, tokenA] ]);
  // Block numbers are nowhere near 2^256, but the verifier does not know
  // that (nor, when the Maker is dishonest, that `window` fits in a UInt),
  // so the deadline computation is guarded at runtime.
  enforce(window <= UInt.max && thisConsensusTime() <= UInt.max - window, "deadline overflows");
  const deadline = thisConsensusTime() + window;
  Swap.deadline.set(deadline);
  Maker.interact.deposited(getContract());
  commit();

  try {
    const [ [], kAccept ] =
      call(Taker.accept)
        .pay(() => [ [amtB, tokenB] ])
        .check(() => check(this == taker, "only the named taker"))
        .throwTimeout(absoluteTime(deadline), null);
    transfer(amtB, tokenB).to(Maker);
    transfer(amtA, tokenA).to(taker);
    kAccept(null);
  } catch (_) {
    // Anyone may trigger the refund, so the Maker's deposit cannot be
    // stranded by the Maker going silent either.
    const [ [], kRefund ] = call(Anyone.refund);
    transfer(amtA, tokenA).to(Maker);
    kRefund(null);
  }
  commit();
  exit();
});
