'reach 0.1';

// An API's branches are local, but every path must still return its result.
export const main = Reach.App(() => {
  setOptions({ connectors: [ETH] });
  const A = Participant('A', { ready: Fun([], Null) });
  const P = API({ f: Fun([UInt], UInt) });
  init();
  A.publish();
  A.interact.ready();
  commit();
  const [[n], k] = call(P.f);
  if (n > 5) { k(1); } else { }
  commit();
  exit();
});
