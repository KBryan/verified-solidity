'reach 0.1';

// Rock, paper, scissors for a wager, with commit-reveal and timeouts.
// Alice deploys and stakes the wager; Bob matches it. Each round Alice
// commits to a hand, Bob plays a hand in the clear, and Alice reveals.
// A draw replays the round. The winner takes both stakes. A player who
// stops responding forfeits everything to the other after `deadline`.

const [ isHand, ROCK, PAPER, SCISSORS ] = makeEnum(3);
const [ isOutcome, B_WINS, DRAW, A_WINS ] = makeEnum(3);

// Paper beats rock, scissors beats paper, rock beats scissors. Written as
// a table rather than `(handAlice + (4 - handBob)) % 3` so there is no
// arithmetic for the verifier to bound.
const beats = (x, y) =>
  (x == PAPER && y == ROCK)
  || (x == SCISSORS && y == PAPER)
  || (x == ROCK && y == SCISSORS);
const winner = (handAlice, handBob) =>
  (beats(handAlice, handBob) ? A_WINS
   : (beats(handBob, handAlice) ? B_WINS : DRAW));

// The whole outcome table, checked at compile time.
assert(winner(ROCK, ROCK) == DRAW);
assert(winner(ROCK, PAPER) == B_WINS);
assert(winner(ROCK, SCISSORS) == A_WINS);
assert(winner(PAPER, ROCK) == A_WINS);
assert(winner(PAPER, PAPER) == DRAW);
assert(winner(PAPER, SCISSORS) == B_WINS);
assert(winner(SCISSORS, ROCK) == B_WINS);
assert(winner(SCISSORS, PAPER) == A_WINS);
assert(winner(SCISSORS, SCISSORS) == DRAW);

const Player = {
  ...hasRandom,
  getHand: Fun([], UInt),
  seeOutcome: Fun([UInt], Null),
  informTimeout: Fun([], Null),
};

export const main = Reach.App(() => {
  setOptions({ connectors: [ETH], verifyArithmetic: true });
  const Alice = Participant('Alice', {
    ...Player,
    wager: UInt, // wei
    deadline: UInt, // blocks a player has to act
  });
  const Bob = Participant('Bob', {
    ...Player,
    acceptWager: Fun([UInt], Null),
  });
  init();

  const informTimeout = () => {
    each([Alice, Bob], () => {
      interact.informTimeout();
    });
  };

  Alice.only(() => {
    const wager = declassify(interact.wager);
    const deadline = declassify(interact.deadline);
  });
  // Both stakes are held at once, so `2 * wager` must fit in a UInt.
  Alice.publish(wager, deadline)
    .check(() => {
      check(wager <= UInt.max / 2, "wager too large");
      // A deadline this large could never pass; rejecting it also tells
      // the verifier that `UInt.max - deadline` below cannot wrap.
      check(deadline <= UInt.max / 2, "deadline too large");
    })
    .pay(wager);
  // Each step's deadline is `deadline` blocks after the previous
  // consensus step. The verifier cannot bound the block number, so the
  // addition is guarded at runtime; it can only fail near 2^256 blocks.
  const nextDeadline = () => {
    enforce(thisConsensusTime() <= UInt.max - deadline, "deadline overflows");
    return thisConsensusTime() + deadline;
  };

  const bobBy = nextDeadline();
  commit();

  Bob.only(() => {
    interact.acceptWager(wager);
  });
  Bob.pay(wager)
    .timeout(absoluteTime(bobBy), () => closeTo(Alice, informTimeout));

  var outcome = DRAW;
  invariant(balance() == 2 * wager && isOutcome(outcome));
  while (outcome == DRAW) {
    const commitBy = nextDeadline();
    commit();

    Alice.only(() => {
      const _handAlice = interact.getHand();
      assume(isHand(_handAlice));
      const [_commitAlice, _saltAlice] = makeCommitment(interact, _handAlice);
      const commitAlice = declassify(_commitAlice);
    });
    Alice.publish(commitAlice)
      .timeout(absoluteTime(commitBy), () => closeTo(Bob, informTimeout));
    const playBy = nextDeadline();
    commit();

    unknowable(Bob, Alice(_handAlice, _saltAlice));
    Bob.only(() => {
      const handBob = declassify(interact.getHand());
      assume(isHand(handBob));
    });
    Bob.publish(handBob)
      .check(() => {
        check(isHand(handBob), "not a hand");
      })
      .timeout(absoluteTime(playBy), () => closeTo(Alice, informTimeout));
    const revealBy = nextDeadline();
    commit();

    Alice.only(() => {
      const saltAlice = declassify(_saltAlice);
      const handAlice = declassify(_handAlice);
    });
    Alice.publish(saltAlice, handAlice)
      .check(() => {
        check(isHand(handAlice), "not a hand");
      })
      .timeout(absoluteTime(revealBy), () => closeTo(Bob, informTimeout));
    checkCommitment(commitAlice, saltAlice, handAlice);

    outcome = winner(handAlice, handBob);
    continue;
  }

  assert(outcome == A_WINS || outcome == B_WINS);
  transfer(2 * wager).to(outcome == A_WINS ? Alice : Bob);
  commit();

  each([Alice, Bob], () => {
    interact.seeOutcome(outcome);
  });
  exit();
});
