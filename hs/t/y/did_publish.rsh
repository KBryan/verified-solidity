'reach 0.1';
// What a member of a class can rely on, if `didPublish` says that it sent.

export const main = Reach.App(() => {
  setOptions({ connectors: [ETH, ALGO] });
  const A = Participant('Alice', {});
  const C = ParticipantClass('Carol', { x: UInt, log: Fun([UInt], Null) });
  init();
  A.publish();
  commit();
  C.only(() => {
    const _x = interact.x;
    const x1 = declassify(_x);
  });
  C.publish(x1);
  const first = this;
  C.only(() => {
    const mine = didPublish();
    if (mine) {
      assert(x1 == _x, 'my value');
    }
  });
  // An `only` inside of an `if`
  if (x1 > 5) {
    C.only(() => {
      if (didPublish()) {
        interact.log(x1);
      }
    });
  }
  commit();
  C.only(() => {
    assume(mine);
    const x2 = declassify(_x);
  });
  C.publish(x2);
  require(this == first, 'same member');
  require(x1 == x2, 'same value');
  commit();
});

// Bob does not send in the first step, so his answer is `false`.
export const notTheSender = Reach.App(() => {
  setOptions({ connectors: [ETH, ALGO] });
  const A = Participant('Alice', {});
  const B = Participant('Bob', {});
  const D = Participant('Dan', {});
  init();
  A.publish();
  B.only(() => { const b = didPublish(); });
  D.only(() => { assume(!didPublish()); });
  commit();
  D.publish();
  commit();
  B.publish(b);
  require(!b, 'Bob did not send');
  commit();
});
