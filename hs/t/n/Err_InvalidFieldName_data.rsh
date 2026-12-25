'reach 0.1';
export const main = Reach.App(() => {
  const A = Participant('A', { d: Data({'a b': UInt}) });
  init();
  A.publish();
  commit();
  exit();
});
