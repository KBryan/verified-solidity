'reach 0.1';
export const main = Reach.App(() => {
  const A = Participant('A', {});
  const V = View('V', { 'a() external {} function b': UInt });
  init();
  A.publish();
  V['a() external {} function b'].set(1);
  commit();
  A.publish();
  commit();
  exit();
});
