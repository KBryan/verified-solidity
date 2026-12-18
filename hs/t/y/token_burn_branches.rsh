'reach 0.1';

// Branches that burn or destroy a token stay local, so the code after each
// one is emitted once instead of being copied into every branch.
export const main = Reach.App(() => {
  const A = Participant('A', { cs: Array(Bool, 8) });
  init();
  A.only(() => { const cs = declassify(interact.cs); });
  A.publish(cs);
  const t = new Token({ supply: 100 });
  const u = new Token({ supply: 1 });
  if (cs[0]) { t.burn(1); }
  if (cs[1]) { t.burn(2); } else { t.burn(10); }
  if (cs[2]) { t.burn(3); }
  if (cs[3]) { t.burn(4); }
  if (cs[4]) { t.burn(5); }
  if (cs[5]) { t.burn(6); }
  if (cs[6]) { t.burn(7); }
  if (cs[7]) { u.burn(); u.destroy(); } else { u.burn(); u.destroy(); }
  const burned =
    (cs[0] ? 1 : 0) + (cs[1] ? 2 : 10) + (cs[2] ? 3 : 0) + (cs[3] ? 4 : 0)
    + (cs[4] ? 5 : 0) + (cs[5] ? 6 : 0) + (cs[6] ? 7 : 0);
  assert(balance(t) == 100 - burned);
  assert(t.supply() == 100 - burned);
  assert(u.destroyed());
  t.burn();
  t.destroy();
  commit();
  exit();
});
