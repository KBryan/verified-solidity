'reach 0.1';
// The callback of `map` runs once for each element, so this would return a
// result three times.
export const main = Reach.App(() => {
  const A = Participant('A', {});
  const U = API('U', { g: Fun([Array(UInt, 3)], UInt) });
  init();
  A.publish();
  commit();
  const [[a], k] = call(U.g);
  const b = a.map((v) => { k(v); return v; });
  commit();
  exit();
});
