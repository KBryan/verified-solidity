'reach 0.1';
'use strict';

// Equal literals are still known to be equal, whatever is in them
export const main = Reach.App(() => {
  const A = Participant('A', { b: Bool });
  init();
  A.only(() => { const b = declassify(interact.b); });
  A.publish(b);
  assert(digest('plumless') == digest('plumless'), 'Bytes');
  assert(digest('') == digest(''), 'empty');
  assert(digest(BytesDyn('plumless')) == digest(BytesDyn('plumless')), 'BytesDyn');
  assert(digest(StringDyn('žluťoučký')) == digest(StringDyn('žluťoučký')), 'StringDyn');
  commit();
  exit();
});
