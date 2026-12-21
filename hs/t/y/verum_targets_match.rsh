'reach 0.1';
// Verum lowering target: `match` is Reach's `.match` on a bound variable,
// inside an immediately invoked arrow, in pure and consensus code.
const Shape = Data({ Circle: Object({ r: UInt }), Sq: UInt, Empty: Null });
const Circle = Shape.Circle;
const Sq = Shape.Sq;
const Empty = Shape.Empty();
const area = (s$arg) => { const s = is(s$arg, Shape); return is((() => { const m$1 = s; return m$1.match({ Circle: ({ r }) => { return (r * 3); }, Sq: (x) => { return x; }, default: (_) => { return 0; } }); })(), UInt); };
assert(area(Circle({ r: 2 })) == 6);
assert(area(Sq(4)) == 4);
assert(area(Empty) == 0);
export const main = Reach.App(() => {
  setOptions({ verifyArithmetic: true });
  setOptions({ connectors: [ETH] });
  const A = Participant("A", { s: UInt });
  init();
  A.only(() => { const s = declassify(interact.s); });
  A.publish(s).check(() => { check(s < 1000); });
  const v = (() => { const m$2 = Sq(s); return m$2.match({ Circle: ({ r }) => { return r; }, Sq: (x) => { return x; }, Empty: () => { return 0; } }); })();
  assert(v == s);
  commit();
  exit();
});
