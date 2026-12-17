'reach 0.1';

// LmsVerifier as a contract of its own, for index.rsh to call. The original
// links the verifier into the account as an internal library; Reach's
// Solidity for both together is over the EIP-170 size limit, so here they
// are two deployments.
//
// `verifySingleLevel(pk, sig, digest)` is a view: it reverts unless `sig` is
// a valid signature of `digest` under `pk`, and otherwise returns true.

import { PubKey, Sig, lmsVerify } from './lms.rsh';

export const main = Reach.App(() => {
  setOptions({ connectors: [ETH] });

  const Deployer = Participant('Deployer', {
    ready: Fun([], Null),
  });
  const V = View({
    verifySingleLevel: Fun([PubKey, Sig, Bytes(32)], Bool),
  });
  init();

  Deployer.only(() => {
    interact.ready();
  });
  Deployer.publish();

  // Nothing ever leaves this state: the contract exists for its view.
  var alive = true;
  { V.verifySingleLevel.set((pk, sig, msg) => {
      lmsVerify(Struct.toObject(pk), sig, msg);
      return true;
    }); }
  invariant(balance() == 0 && alive);
  while (alive) {
    commit();
    Deployer.publish();
    alive = true;
    continue;
  }

  commit();
  exit();
});
