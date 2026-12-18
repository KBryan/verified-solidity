'reach 0.1';

// Transfers inside branches keep the code after them single: each `if` and
// `switch` here stays a local branch, with the balance merged after it,
// instead of copying the rest of the program into both of its branches
// (2^12 copies here).
export const main = Reach.App(() => {
  setOptions({ connectors: [ETH] });
  const A = Participant('A', { tok: Token, xs: Array(UInt, 12), k: Maybe(UInt) });
  init();
  A.only(() => {
    const [tok, xs, k] = declassify([interact.tok, interact.xs, interact.k]);
  });
  A.publish(tok, xs, k).pay(12);
  if (xs[0] > 5) { transfer(1).to(A); }
  if (xs[1] > 5) { transfer(1).to(A); }
  if (xs[2] > 5) { transfer(1).to(A); }
  if (xs[3] > 5) { transfer(1).to(A); }
  if (xs[4] > 5) { transfer(1).to(A); }
  if (xs[5] > 5) { transfer(1).to(A); }
  if (xs[6] > 5) { transfer(1).to(A); }
  if (xs[7] > 5) { transfer(1).to(A); }
  if (xs[8] > 5) { transfer(1).to(A); }
  if (xs[9] > 5) { transfer(1).to(A); }
  if (xs[10] > 5) { transfer(1).to(A); }
  if (xs[11] > 5) { transfer(1).to(A); }
  transfer(balance()).to(A);
  commit();
  A.pay([[3, tok]]);
  switch (k) {
    case None: { transfer(1, tok).to(A); }
    case Some: { if (k > 3) { transfer(2, tok).to(A); } }
  }
  transfer(balance(tok), tok).to(A);
  commit();
});
