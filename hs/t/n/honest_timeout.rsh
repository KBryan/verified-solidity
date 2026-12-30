'reach 0.1';
// After a timeout, Bob did not send, so what he assumes says nothing.
export const main = Reach.App(() => {
  const A = Participant('Alice', { p: UInt });
  const B = Participant('Bob', {});
  init();
  A.only(() => { const p = declassify(interact.p); });
  A.publish(p);
  commit();
  B.only(() => { assume(p == 1); });
  B.publish().timeout(relativeTime(10), () => {
    A.publish();
    require(p == 1, "p is 1");
    commit();
    exit();
  });
  require(p == 1, "Bob checked p");
  commit();
});
