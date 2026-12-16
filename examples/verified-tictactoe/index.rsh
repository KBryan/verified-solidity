'reach 0.1';
'use strict';

// Tic-tac-toe for a wager. Both players stake the same amount, a
// commit-reveal coin flip decides who moves first, and the players then
// alternate moves on chain. The winner takes both stakes; a full board
// with no line returns each stake. A player who stops responding forfeits
// both stakes to the other after `deadline` blocks.
const ROWS = 3;
const COLS = 3;
const CELLS = ROWS * COLS;
const Board = Array(Bool, CELLS);
const State = Object({ xsTurn: Bool,
                       xs: Board,
                       os: Board });

const boardMt =
      Array.replicate(9, false);

const tttInitial = (XisFirst) =>
      ({ xsTurn: XisFirst,
         xs: boardMt,
         os: boardMt });

const cellBoth = (st, i) =>
      (st.xs[i] || st.os[i]);

const marksAll = (st) =>
      Array.iota(9).map(i => cellBoth(st, i));

const cell = (r, c) => c + r * COLS;

const op = (op, rhs) => (lhs) => op(lhs, rhs);

const seq = (b, r, c, dr, dc) =>
      (b[cell(r, c)] &&
       b[cell(r+dr, dc(c))] &&
       b[cell(r+dr+dr, dc(dc(c)))]);

const row = (b, r) => seq(b, r, 0, 0, op(add, 1));
const col = (b, c) => seq(b, 0, c, 1, op(add, 0));

const winningP = (b) =>
      (row(b, 0) || row(b, 1) || row(b, 2) ||
       col(b, 0) || col(b, 1) || col(b, 2) ||
       seq(b, 0, 0, 1, op(add, 1)) ||
       seq(b, 0, 2, 1, op(sub, 1)));

const completeP = (b) => b.and();

const tttDone = (st) =>
      (winningP(st.xs)
       || winningP(st.os)
       || completeP(marksAll(st)));

const legalMove = (m) => (0 <= m && m < CELLS);
const validMove = (st, m) => (! cellBoth(st, m));

function getValidMove(interact, st) {
  const _m = interact.getMove(st);
  assume(legalMove(_m));
  assume(validMove(st, _m));
  return declassify(_m); }

function applyMove(st, m) {
  require(legalMove(m));
  require(validMove(st, m));
  const turn = st.xsTurn;
  return { xsTurn: ! turn,
           xs: (turn ? st.xs.set(m, true) : st.xs),
           os: (turn ? st.os : st.os.set(m, true)) }; }

const tttWinnerIsX = ( st ) => winningP(st.xs);
const tttWinnerIsO = ( st ) => winningP(st.os);

// Protocol

const Player =
      { ...hasRandom,
        getMove: Fun([State], UInt),
        endsWith: Fun([State], Null),
        informTimeout: Fun([], Null) };
const Alice =
      { ...Player,
        getWager: Fun([], UInt),
        getDeadline: Fun([], UInt) };
const Bob =
      { ...Player,
        acceptWager: Fun([UInt], Null) };

export const main =
  Reach.App(() => {
    setOptions({ connectors: [ETH], verifyArithmetic: true });
    const A = Participant('A', Alice);
    const B = Participant('B', Bob);
    init();

    const informTimeout = () => {
      each([A, B], () => {
        interact.informTimeout(); }); };

    A.only(() => {
      const wagerAmount = declassify(interact.getWager());
      const deadline = declassify(interact.getDeadline());
      const _coinFlipA = interact.random();
      const commitA = declassify(digest(_coinFlipA)); });
    A.publish(wagerAmount, deadline, commitA)
      .check(() => {
        // Both stakes are held at once, so `2 * wagerAmount` must fit.
        check(wagerAmount <= UInt.max / 2, "wager too large");
        // A deadline this large could never pass; rejecting it also tells
        // the verifier that `UInt.max - deadline` below cannot wrap.
        check(deadline <= UInt.max / 2, "deadline too large"); })
      .pay(wagerAmount);

    // Each step's deadline is `deadline` blocks after the previous
    // consensus step. The verifier cannot bound the block number, so the
    // addition is guarded at runtime; it can only fail near 2^256 blocks.
    const nextDeadline = () => {
      enforce(thisConsensusTime() <= UInt.max - deadline, "deadline overflows");
      return thisConsensusTime() + deadline; };

    const joinBy = nextDeadline();
    commit();

    B.only(() => {
      interact.acceptWager(wagerAmount);
      const coinFlipB = declassify(interact.random()); });
    B.publish(coinFlipB)
      .pay(wagerAmount)
      .timeout(absoluteTime(joinBy), () => closeTo(A, informTimeout));
    const revealBy = nextDeadline();
    commit();

    A.only(() => {
      const coinFlipA = declassify(_coinFlipA); });
    A.publish(coinFlipA)
      .timeout(absoluteTime(revealBy), () => closeTo(B, informTimeout));

    require(commitA == digest(coinFlipA));
    // Same parity of the two flips means X (Alice) moves first.
    const XisFirst = (coinFlipA % 2) == (coinFlipB % 2);

    var state = tttInitial(XisFirst);
    invariant(balance() == (2 * wagerAmount));
    while ( ! tttDone(state) ) {
      const moveBy = nextDeadline();
      if ( state.xsTurn ) {
        commit();

        A.only(() => {
          const moveA = getValidMove(interact, state); });
        A.publish(moveA)
          .timeout(absoluteTime(moveBy), () => closeTo(B, informTimeout));

        state = applyMove(state, moveA);
        continue; }
      else {
        commit();

        B.only(() => {
          const moveB = getValidMove(interact, state); });
        B.publish(moveB)
          .timeout(absoluteTime(moveBy), () => closeTo(A, informTimeout));

        state = applyMove(state, moveB);
        continue; } }

    if ( tttWinnerIsX(state) ) {
      transfer(2 * wagerAmount).to(A);
    } else if ( tttWinnerIsO(state) ) {
      transfer(2 * wagerAmount).to(B);
    } else {
      transfer(wagerAmount).to(A);
      transfer(wagerAmount).to(B);
    }
    commit();

    each([A, B], () => {
      interact.endsWith(state); });
    exit(); });
