'reach 0.1';

// The fourth argument of `View` has names that do not get the view's in front.
export const main = Reach.App(() => {
  const A = Participant('A', {});
  const V = View('V', { f: Fun([UInt], Bool) }, { f: ['alias'] }, { f: ['exact', 'other'] });
  init();
  A.publish();
  V.f.set((n) => n > 1);
  commit();
  A.publish();
  commit();
});
