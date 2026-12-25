'reach 0.1';
// Unusual names that the compiler accepts, next to those of
// t/n/Err_InvalidFieldName_*.rsh, which it does not
export const main = Reach.App(() => {
  const A = Participant('A', {
    o: Object({ '0': UInt, $a: Bool, b_: UInt, c_1: UInt }),
    d: Data({ e_1: UInt, $e: Null }),
    show_1: Fun([UInt], Null),
  });
  const V = View('V', { v_1: UInt });
  init();
  A.only(() => { const [o, d] = declassify([interact.o, interact.d]); });
  A.publish(o, d);
  V.v_1.set(o['0']);
  commit();
  A.interact.show_1(o.b_);
  A.publish();
  commit();
  exit();
});
