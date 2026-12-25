"reach 0.1";

// Every assertion is false for some input. Each repeats the condition of a
// branch, as if that branch were always taken. t/y/sol_only_branch_range.rsh
// has true claims about the same values.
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

  assert(subV[0] >= subV[1], "sub");
  assert(addV[0] <= UInt.max - addV[1], "add");
  assert(mulV[0] == 0 || mulV[1] <= UInt.max / mulV[0], "mul");
  assert(mdV[0] < UInt.max || mdV[1] < UInt.max, "muldiv");
  assert(wide <= UInt256(UInt.max), "cast");
  assert(fnV[0] >= fnV[1], "sub in a function");
  assert(bothV[0] >= bothV[1], "sub after &&");
  assert(may.match({ None: () => true, Some: (v) => v >= 5 }), "sub in a match");
  commit();
  A.interact.see(dSub); A.interact.see(dAdd); A.interact.see(dMul); A.interact.see(dMd);
  A.interact.see(dCast); A.interact.see(dFn); A.interact.see(dBoth); A.interact.see(dMay);
  A.publish();
  commit();
});
