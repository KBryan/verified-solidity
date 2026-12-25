'reach 0.1';
'use strict';

// 'plumless' and 'buckeroo' have the same CRC-32, by which the verifier used to
// know literals, so it proved every one of these false claims
export const main = Reach.App(() => {
  const A = Participant('A', { b: Bool });
  init();
  A.only(() => { const b = declassify(interact.b); });
  A.publish(b);
  assert((b ? 'plumless' : 'buckeroo') == 'plumless', 'Bytes');
  assert(digest(BytesDyn('plumless')) == digest(BytesDyn('buckeroo')), 'BytesDyn');
  assert(digest(StringDyn('plumless')) == digest(StringDyn('buckeroo')), 'StringDyn');
  commit();
  exit();
});
