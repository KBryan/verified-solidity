'reach 0.1';
// An interface with a refinement. Reach assumes it of an honest participant
// only, so the last claim fails. verum_probe_imported_interface.verum imports
// the interface and makes the same claim.
export const I = { get: Fun([], Refine(UInt, (v) => v < 9, 'small')) };
export const main = Reach.App(() => {
  setOptions({ connectors: [ETH, ALGO] });
  const A = Participant('A', { ...I });
  init();
  A.only(() => {
    const x = declassify(interact.get());
    assert(x < 9, 'assumed of an honest A');
  });
  A.publish(x);
  assert(x < 9, 'not required of a dishonest A');
  commit();
  exit();
});
