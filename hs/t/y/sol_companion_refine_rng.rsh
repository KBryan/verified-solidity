'reach 0.1';

// verify.json must report every predicate the verifier assumes of a remote
// result: a Refine on the result type (here itself refined twice), and both
// operands of a function type refined twice, not the generated glue closure.
export const main = Reach.App(() => {
  setOptions({ connectors: [ETH] });
  const A = Participant('A', {});
  init();
  A.publish();
  const ChildCode = ContractCode({ ETH: 'sol_companion_child.sol:Child' });
  const childNew = new Contract(ChildCode, {});
  const child = childNew();
  const Small = Refine(Refine(UInt, (r) => r < 1001), (r) => r > 0);
  const F = Refine(Fun([UInt], Small), (([x]) => x < 1000), (([x], r) => r > x));
  const c = remote(child, {
    f: Refine(F, (([x]) => x < 500), (([x], r) => r < 100)),
  });
  const r = c.f(1);
  enforce(r > 1 && r < 100);
  commit();
  exit();
});
