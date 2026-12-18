'reach 0.1';

// Constants used in a later step (`Z`, its digest, and the literal the
// optimizer shares with `Z` inside the loop) are recomputed there instead of
// being saved as contract state.
export const main = Reach.App(() => {
  const A = Participant('A', { x: Bytes(32) });
  const P = API('P', { f: Fun([Bytes(32)], Bool) });
  const V = View('V', { zd: Digest });
  init();
  A.only(() => { const x = declassify(interact.x); });
  A.publish(x);
  const Z = Bytes(32).pad('');
  enforce(x != Z);
  const zd = digest(Z);
  V.zd.set(zd);
  commit();
  A.publish();
  const [ done, n ] = parallelReduce([ false, 0 ])
    .invariant(balance() == 0)
    .while(!done && n < 10)
    .api(P.f, (y, k) => {
      const ok = y != Z && digest(y) != zd;
      k(ok);
      return [ ok, n + 1 ];
    });
  commit();
  exit();
});
