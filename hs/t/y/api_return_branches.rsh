'reach 0.1';

// An API that returns from inside branches keeps the code after them single:
// each `if` stays a local branch, instead of copying the rest of the program,
// later consensus steps included, into both of its branches (2^8 copies here).
export const main = Reach.App(() => {
  setOptions({ connectors: [ETH] });
  const A = Participant('A', { ready: Fun([], Null) });
  const P = API({ f: Fun([UInt], UInt) });
  init();
  A.publish();
  A.interact.ready();
  commit();
  const [[n0], k0] = call(P.f);
  if (n0 > 5) { k0(1); } else { k0(0); }
  commit();
  const [[n1], k1] = call(P.f);
  if (n1 > 5) { k1(1); } else { k1(0); }
  commit();
  const [[n2], k2] = call(P.f);
  if (n2 > 5) { k2(1); } else { k2(0); }
  commit();
  const [[n3], k3] = call(P.f);
  if (n3 > 5) { k3(1); } else { k3(0); }
  commit();
  const [[n4], k4] = call(P.f);
  if (n4 > 5) { k4(1); } else { k4(0); }
  commit();
  const [[n5], k5] = call(P.f);
  if (n5 > 5) { k5(1); } else { k5(0); }
  commit();
  const [[n6], k6] = call(P.f);
  if (n6 > 5) { k6(1); } else { k6(0); }
  commit();
  const [[n7], k7] = call(P.f);
  if (n7 > 5) { k7(1); } else { k7(0); }
  commit();
  exit();
});
