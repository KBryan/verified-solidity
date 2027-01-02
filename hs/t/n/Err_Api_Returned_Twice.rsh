'reach 0.1';
// Calling an API's return function does not end the block: when `x > 100`,
// this returned `false` and then `true`.
export const main = Reach.App(() => {
  const A = Participant('A', {});
  const U = API('U', { withdraw: Fun([UInt], Bool) });
  init();
  A.publish();
  commit();
  const [[x], k] = call(U.withdraw);
  if (x > 100) {
    k(false);
  }
  k(true);
  commit();
  exit();
});
