'reach 0.1';

// The arguments and logs of `submit` are over Algorand's limits (issue #12)
export const main = Reach.App(() => {
  setOptions({ connectors: [ALGO] });
  const D = Participant('D', {});
  const A = API('A', { submit: Fun([Bytes(1793), Bytes(1280), Digest], Null) });
  init();
  D.publish();
  commit();
  const [ _, k ] = call(A.submit);
  k(null);
  commit();
  exit();
});
