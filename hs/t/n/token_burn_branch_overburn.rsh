'reach 0.1';

// Two branches that each burn 6 of 10: the second can overdraw.
export const main = Reach.App(() => {
  const A = Participant('A', { c: Bool, d: Bool });
  init();
  A.only(() => {
    const c = declassify(interact.c);
    const d = declassify(interact.d);
  });
  A.publish(c, d);
  const t = new Token({ supply: 10 });
  if (c) { t.burn(6); }
  if (d) { t.burn(6); }
  t.burn();
  t.destroy();
  commit();
  exit();
});
