"reach 0.1";

// What is computed in a branch is known there, and where the branches meet.
// t/n/sol_only_branch_range.rsh has false claims about the same values.
export const main = Reach.App(() => {
  setOptions({ connectors: [ETH] });
  const T = Tuple(UInt, UInt);
  const A = Participant("A", {
    subV: T, addV: T, mulV: T, fnV: T, bothV: T, mdV: T,
    wide: UInt256, may: Maybe(UInt), see: Fun([UInt], Null),
  });
  init();
  A.only(() => {
    const [subV, addV, mulV, fnV, bothV, mdV] =
      declassify([interact.subV, interact.addV, interact.mulV, interact.fnV, interact.bothV, interact.mdV]);
    const [wide, may] = declassify([interact.wide, interact.may]);
  });
  A.publish(subV, addV, mulV, fnV, bothV, mdV, wide, may);
  // The verifier does not assume that what is published is at most UInt.max.
  check(addV[0] <= UInt.max && addV[1] <= UInt.max);
  const subIf = ([x, y]) => { if (x >= y) { return x - y; } else { return 0; } };

  const dSub = subV[0] >= subV[1] ? subV[0] - subV[1] : 0;
  const dAdd = addV[0] <= UInt.max - addV[1] ? addV[0] + addV[1] : UInt.max;
  const dMul = mulV[0] < 1000 && mulV[1] < 1000 ? mulV[0] * mulV[1] : 0;
  const dMd = mdV[0] < 1000 && mdV[1] < 1000 ? muldiv(mdV[0], mdV[1], 2) : 0;
  const dCast = wide <= UInt256(UInt.max) ? UInt(wide) : 0;
  const dFn = subIf(fnV);
  const dBoth = bothV[0] >= bothV[1] && bothV[0] - bothV[1] > 3 ? 1 : 0;
  const dMay = may.match({ None: () => 0, Some: (v) => (v >= 5 ? v - 5 : 0) });

  assert(dSub <= subV[0], "sub");
  assert(subV[0] < subV[1] || dSub == subV[0] - subV[1], "sub is exact");
  assert(dAdd >= addV[0], "add");
  assert(dMul < 1000000, "mul");
  assert(dMd < 500000, "muldiv");
  assert(wide > UInt256(UInt.max) || UInt256(dCast) == wide, "cast");
  assert(dFn <= fnV[0], "sub in a function");
  assert(dBoth == 0 || bothV[0] >= bothV[1], "sub after &&");
  assert(may.match({ None: () => dMay == 0, Some: (v) => dMay <= v }), "sub in a match");
  commit();
  A.interact.see(dSub); A.interact.see(dAdd); A.interact.see(dMul); A.interact.see(dMd);
  A.interact.see(dCast); A.interact.see(dFn); A.interact.see(dBoth); A.interact.see(dMay);
  A.publish();
  commit();
});
