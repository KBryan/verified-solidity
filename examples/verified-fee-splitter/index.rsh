'reach 0.1';

// Forwards each payment to its recipient, less a fee in basis points that
// goes to the Owner. It never holds funds between calls.

const BPS = 10000;
// Multiply before dividing, so that the fee keeps its precision.
const feeOf = (amt, bps) => amt * bps / BPS;

export const main = Reach.App(() => {
  setOptions({ connectors: [ETH] });
  const Owner = Participant('Owner', { bps: UInt });
  const Payer = API('Payer', { pay: Fun([Address, UInt], UInt) });
  init();

  Owner.only(() => { const bps = declassify(interact.bps); });
  Owner.publish(bps).check(() => { check(bps <= BPS, "fee is at most 100%"); });
  const [] = parallelReduce([])
    .invariant(balance() == 0, "holds no funds")
    .while(true)
    .api_(Payer.pay, (to, amt) => {
      check(amt <= UInt.max / BPS, "amount too large");
      return [ amt, (k) => {
        const fee = feeOf(amt, bps);
        assert(fee <= amt, "the fee never exceeds the payment");
        transfer(fee).to(Owner);
        transfer(amt - fee).to(to);
        k(fee);
        return [];
      } ];
    });
  commit();
  exit();
});
