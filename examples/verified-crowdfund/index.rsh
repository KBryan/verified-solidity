'reach 0.1';
'use strict';

// All-or-nothing crowdfunding. The Creator sets a goal and a funding window.
// Until the window closes, anyone may pledge with `Backer_contribute`. Then
// anyone calls `Anyone_close`: if the pledges reach the goal, the Creator
// receives all of them; otherwise every pledge is refunded through
// `Backer_refund`, which anyone may call on a backer's behalf, and the
// program ends when the last refund is paid.

export const main = Reach.App(() => {
  setOptions({ connectors: [ETH], verifyArithmetic: true });
  const Creator = Participant('Creator', {
    goal: UInt,
    // In blocks.
    window: UInt,
    launched: Fun([Contract], Null),
  });
  const Backer = API('Backer', {
    contribute: Fun([UInt], UInt),
    refund: Fun([Address], UInt),
  });
  const Anyone = API('Anyone', {
    close: Fun([], Bool),
  });
  const Campaign = View('Campaign', {
    goal: UInt,
    deadline: UInt,
    raised: UInt,
    pledged: Fun([Address], UInt),
  });
  init();

  Creator.only(() => {
    const goal = declassify(interact.goal);
    const window = declassify(interact.window);
  });
  Creator.publish(goal, window);
  // Block numbers are far below 2^256 but the verifier does not know that
  // (nor, when the Creator is dishonest, that `window` fits in a UInt).
  enforce(window <= UInt.max && thisConsensusTime() <= UInt.max - window,
    "deadline overflows");
  const deadline = thisConsensusTime() + window;
  Campaign.goal.set(goal);
  Campaign.deadline.set(deadline);
  Creator.interact.launched(getContract());

  const pledges = new Map(UInt);
  Campaign.pledged.set((who) => fromSome(pledges[who], 0));

  // Phase 1: collect pledges until the deadline.
  const [ open, raised ] =
    parallelReduce([ true, 0 ])
      .define(() => { Campaign.raised.set(raised); })
      .invariant(balance() == raised, "balance is the amount raised")
      .invariant(pledges.all((p) => p <= raised), "no pledge exceeds the total")
      .while(open)
      .api_(Backer.contribute, (amt) => {
        check(amt > 0, "empty pledge");
        return [ amt, (k) => {
          // No overflow: `raised` is the contract's balance, and each pledge
          // is at most `raised` (the second invariant).
          const pledged = fromSome(pledges[this], 0) + amt;
          pledges[this] = pledged;
          k(pledged);
          return [ true, raised + amt ];
        } ];
      })
      .timeout(absoluteTime(deadline), () => {
        const [ [], kClose ] = call(Anyone.close);
        kClose(raised >= goal);
        return [ false, raised ];
      });

  if (raised >= goal) {
    transfer(raised).to(Creator);
    commit();
    exit();
  }

  // Phase 2: the goal was missed, so every pledge is refunded. Anyone may
  // push a refund to its backer, and the phase ends when nothing is left.
  const [ left ] =
    parallelReduce([ raised ])
      .define(() => { Campaign.raised.set(left); })
      .invariant(balance() == left, "balance covers the refunds")
      .while(left > 0)
      .api_(Backer.refund, (who) => {
        check(isSome(pledges[who]), "nothing to refund");
        return [ (k) => {
          const owed = fromSome(pledges[who], 0);
          // The pledges sum to `left`, so one pledge never exceeds it, but
          // the verifier cannot prove facts about a Map's sum under --sol.
          enforce(owed <= left, "pledge exceeds funds");
          delete pledges[who];
          transfer(owed).to(who);
          k(owed);
          return [ left - owed ];
        } ];
      });
  commit();
  exit();
});
