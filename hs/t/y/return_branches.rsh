'reach 0.1';

// Calls to a function that returns from inside its branches keep the code
// after them single: each call stays a local block that sets its result,
// with the balance merged after it, instead of copying the rest of the
// program to every `return` (2^12 copies here).
export const main = Reach.App(() => {
  setOptions({ connectors: [ETH] });
  const A = Participant('A', { tok: Token, xs: Array(UInt, 12), k: Maybe(UInt) });
  init();
  A.only(() => {
    const [tok, xs, k] = declassify([interact.tok, interact.xs, interact.k]);
  });
  A.publish(tok, xs, k).pay(12);
  const f = (i) => {
    if (xs[i] > 5) {
      transfer(1).to(A);
      return 1;
    } else {
      return 0;
    }
  };
  const a0 = f(0);
  const a1 = f(1);
  const a2 = f(2);
  const a3 = f(3);
  const a4 = f(4);
  const a5 = f(5);
  const a6 = f(6);
  const a7 = f(7);
  const a8 = f(8);
  const a9 = f(9);
  const a10 = f(10);
  const a11 = f(11);
  const s = a0 + a1 + a2 + a3 + a4 + a5 + a6 + a7 + a8 + a9 + a10 + a11;
  // The results are tracked with the balance: exactly s was sent.
  assert(a3 == (xs[3] > 5 ? 1 : 0));
  transfer(12 - s).to(A);
  commit();
  A.pay([[3, tok]]);
  const g = () => {
    switch (k) {
      case None: { transfer(1, tok).to(A); return 1; }
      case Some: {
        if (k > 3) { transfer(2, tok).to(A); return 2; }
        else { return 0; }
      }
    }
  };
  const t = g();
  transfer(3 - t, tok).to(A);
  commit();
});
