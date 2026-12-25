'reach 0.1';
export const main = Reach.App(() => {
  const A = Participant('A', { 'x; evil()': UInt });
  init();
  A.publish();
  commit();
  exit();
});
