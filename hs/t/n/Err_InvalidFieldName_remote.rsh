'reach 0.1';
export const main = Reach.App(() => {
  setOptions({ connectors: [ETH] });
  const A = Participant('A', { c: Contract });
  init();
  A.only(() => { const c = declassify(interact.c); });
  A.publish(c);
  const r = remote(c, { f: Fun([], Null) }, { f: 'g() external; function h' });
  r.f();
  commit();
  exit();
});
