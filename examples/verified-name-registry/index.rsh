'reach 0.1';
'use strict';

// An ENS-style name registry, verified under `reach sol`.
//
// Names are identified by a 32-byte node, for example an ENS namehash
// computed off-chain. Anyone may register a name that is free or expired by
// paying a fixed fee for a fixed term. While a name is live, its owner may
// point it at an address or transfer it, and anyone may renew it for another
// term. Every fee goes to the treasury in the same transaction, so the
// contract never holds funds: the verifier proves `balance() == 0` after
// every call.

const Node = Bytes(32);
const Record = Object({
  owner: Address,
  addr: Address,
  expires: UInt,
});
const Terms = Object({
  treasury: Address,
  fee: UInt,
  term: UInt,
  zeroAddress: Address,
});

export const main = Reach.App(() => {
  setOptions({ connectors: [ETH], verifyArithmetic: true });
  const Deployer = Participant('Deployer', {
    terms: Terms,
    launched: Fun([Contract], Null),
  });
  const Registrar = API('Registrar', {
    register: Fun([Node, Address], UInt),
    renew: Fun([Node], UInt),
  });
  const Owner = API('Owner', {
    setAddr: Fun([Node, Address], Null),
    transfer: Fun([Node, Address], Null),
  });
  // Untagged, so the ABI has ENS's read functions: owner(bytes32) and
  // addr(bytes32) return the zero address for a name never registered.
  const Read = View({
    owner: Fun([Node], Address),
    addr: Fun([Node], Address),
    expires: Fun([Node], UInt),
    fee: UInt,
    term: UInt,
  });
  const Log = Events({
    Registered: [Node, Address, UInt],
    Renewed: [Node, UInt],
    AddrChanged: [Node, Address],
    Transferred: [Node, Address],
  });
  init();

  Deployer.only(() => {
    const { treasury, fee, term, zeroAddress } = declassify(interact.terms);
  });
  Deployer.publish(treasury, fee, term, zeroAddress)
    .check(() => {
      check(term > 0, "term must be positive");
      // Always true at runtime; it tells the verifier that the published
      // term is a UInt, which it needs to prove `UInt.max - term` safe.
      check(term <= UInt.max, "term fits in a UInt");
    });
  Deployer.interact.launched(getContract());
  Read.fee.set(fee);
  Read.term.set(term);

  const records = new Map(Node, Record);
  const field = (n, f, dflt) => maybe(records[n], dflt, f);
  // Views cannot read the clock, so callers compare `expires` with the
  // current block time: an expired record is free to register again.
  Read.owner.set((n) => field(n, (r) => r.owner, zeroAddress));
  Read.addr.set((n) => field(n, (r) => r.addr, zeroAddress));
  Read.expires.set((n) => field(n, (r) => r.expires, 0));

  const live = (r) => r.expires > thisConsensusSecs();
  const NoRecord = { owner: zeroAddress, addr: zeroAddress, expires: 0 };

  // The clock is not known until the transaction is in a block, so checks
  // that read it are `enforce`d at runtime; the verifier assumes them and
  // proves everything else.
  const [] =
    parallelReduce([])
    .invariant(balance() == 0, "registry holds no funds")
    .while(true)
    .api_(Registrar.register, (n, a) => {
      return [ fee, (ret) => {
        enforce(maybe(records[n], true, (r) => ! live(r)), "name taken");
        enforce(thisConsensusSecs() <= UInt.max - term, "expiry overflows");
        const expires = thisConsensusSecs() + term;
        records[n] = { owner: this, addr: a, expires };
        transfer(fee).to(treasury);
        Log.Registered(n, this, expires);
        ret(expires);
        return [];
      } ];
    })
    .api_(Registrar.renew, (n) => {
      check(isSome(records[n]), "no such name");
      return [ fee, (ret) => {
        const r = fromSome(records[n], NoRecord);
        enforce(live(r), "expired: register it again");
        enforce(r.expires <= UInt.max - term, "expiry overflows");
        const expires = r.expires + term;
        records[n] = { ...r, expires };
        transfer(fee).to(treasury);
        Log.Renewed(n, expires);
        ret(expires);
        return [];
      } ];
    })
    .api_(Owner.setAddr, (n, a) => {
      check(field(n, (r) => r.owner == this, false), "not the owner");
      return [ (ret) => {
        const r = fromSome(records[n], NoRecord);
        enforce(live(r), "expired");
        records[n] = { ...r, addr: a };
        Log.AddrChanged(n, a);
        ret(null);
        return [];
      } ];
    })
    .api_(Owner.transfer, (n, to) => {
      check(field(n, (r) => r.owner == this, false), "not the owner");
      return [ (ret) => {
        const r = fromSome(records[n], NoRecord);
        enforce(live(r), "expired");
        records[n] = { ...r, owner: to };
        Log.Transferred(n, to);
        ret(null);
        return [];
      } ];
    });
  commit();
  exit();
});
