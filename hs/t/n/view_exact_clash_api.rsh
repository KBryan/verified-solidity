'reach 0.1';

export const main = Reach.App(() => {
  const A = Participant('A', {});
  const B = API('B', { g: Fun([UInt], Null) }, { g: 'same' });
  const V = View('V', { f: Fun([UInt], Bool) }, {}, { f: ['same'] });
  init();
  A.publish();
  V.f.set((n) => n > 1);
  commit();
  const [ _, k ] = call(B.g);
  k(null);
  commit();
});
