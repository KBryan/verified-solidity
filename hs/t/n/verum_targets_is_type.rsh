'reach 0.1';
// Verum lowering target: a parameter annotation of the wrong base type is a
// compile-time error.
const f = (a$arg) => { const a = is(a$arg, UInt); return a; };
const y = f(true);
