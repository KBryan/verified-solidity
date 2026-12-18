'reach 0.1';

// As api_return_branch_missing, with the missing result in a nested branch.
export const main = Reach.App(() => {
  setOptions({ connectors: [ETH] });
  const A = Participant('A', { ready: Fun([], Null) });
  const P = API({ f: Fun([UInt], UInt) });
  init();
  A.publish();
  A.interact.ready();
  commit();
  const [[n], k] = call(P.f);
  if (n > 5) { if (n > 9) { k(2); } else { } } else { k(0); }
  commit();
  exit();
});
