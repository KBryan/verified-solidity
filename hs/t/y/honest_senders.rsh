'reach 0.1';
// What a sender may rely on: its own local code, in this step and before it.
// The programs in t/n/honest_*.rsh are what it may not.

// Bob checked before a step that Alice took.
export const earlier = Reach.App(() => {
  setOptions({ connectors: [ETH] });
  const A = Participant('Alice', {});
  const B = Participant('Bob', { x: UInt });
  init();
  B.only(() => { const x = declassify(interact.x); assume(x < 5); });
  A.publish();
  commit();
  B.only(() => { assert(x < 6, "in his next block"); });
  B.publish(x);
  require(x < 5, "x is small");
  commit();
});

// One block has the bound, and the next one needs it.
export const blocks = Reach.App(() => {
  setOptions({ verifyArithmetic: true, connectors: [ETH] });
  const A = Participant('Alice', { x: UInt });
  init();
  A.only(() => { const x = declassify(interact.x); assume(x <= UInt.max / 2); });
  A.only(() => { const y = 2 * x; });
  A.publish(x, y);
  require(x <= UInt.max / 2);
  require(y == 2 * x, "y is the double");
  commit();
});

// Bob did not send in time, and does later.
export const timeout = Reach.App(() => {
  setOptions({ connectors: [ETH] });
  const A = Participant('Alice', { p: UInt });
  const B = Participant('Bob', {});
  init();
  A.only(() => { const p = declassify(interact.p); });
  A.publish(p);
  commit();
  B.only(() => { assume(p == 1); });
  B.publish().timeout(relativeTime(10), () => {
    A.publish();
    commit();
    B.publish();
    require(p == 1, "Bob checked p");
    commit();
    exit();
  });
  commit();
});

// Each of two senders checks for itself.
export const both = Reach.App(() => {
  setOptions({ connectors: [ETH] });
  const A = Participant('Alice', { x: UInt });
  const B = Participant('Bob', { x: UInt });
  init();
  A.publish();
  commit();
  each([A, B], () => { const x = declassify(interact.x); assume(x < 5); });
  race(A, B).publish(x);
  require(x < 5, "x is small");
  commit();
});

// A block in a consensus step counts for its participant's next step.
export const consensus = Reach.App(() => {
  setOptions({ connectors: [ETH] });
  const A = Participant('Alice', { x: UInt });
  const B = Participant('Bob', {});
  init();
  B.publish();
  A.only(() => { const x = declassify(interact.x); assume(x < 5); });
  commit();
  A.publish(x);
  require(x < 5, "x is small");
  commit();
});
