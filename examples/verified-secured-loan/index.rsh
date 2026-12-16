'reach 0.1';
'use strict';

// A collateralised loan. The Borrower deposits `collateral` of a token and
// asks for `principal` (in the network token) to be repaid as `repayment`.
// Any lender may fund the loan with `Lender_fund` before the funding window
// closes; the principal goes straight to the Borrower. The Borrower then
// repays with `Debtor_repay` before maturity and gets the collateral back;
// otherwise, after maturity, anyone may call `Anyone_liquidate` to hand the
// collateral to the lender. If nobody funds the loan in time, anyone may
// call `Anyone_cancel` to return the collateral to the Borrower.

const Params = Object({
  tok: Token,
  collateral: UInt,
  principal: UInt,
  repayment: UInt,
  // Both windows are in blocks.
  fundWindow: UInt,
  maturity: UInt,
});

export const main = Reach.App(() => {
  setOptions({ connectors: [ETH], verifyArithmetic: true });
  const Borrower = Participant('Borrower', {
    params: Params,
    deposited: Fun([Contract], Null),
  });
  const Lender = API('Lender', {
    fund: Fun([], Null),
  });
  const Debtor = API('Debtor', {
    repay: Fun([], Null),
  });
  const Anyone = API('Anyone', {
    cancel: Fun([], Null),
    liquidate: Fun([], Null),
  });
  const Loan = View('Loan', {
    deadline: UInt,
    lender: Address,
  });
  init();

  // Every deadline is a block number; block numbers are far below 2^256 but
  // the verifier does not know that (nor, when the Borrower is dishonest,
  // that `window` fits in a UInt), so each deadline is guarded at runtime.
  const deadlineAfter = (window) => {
    enforce(window <= UInt.max && thisConsensusTime() <= UInt.max - window,
      "deadline overflows");
    return thisConsensusTime() + window;
  };

  Borrower.only(() => {
    const { tok, collateral, principal, repayment, fundWindow, maturity } =
      declassify(interact.params);
    assume(principal <= repayment);
  });
  Borrower.publish(tok, collateral, principal, repayment, fundWindow, maturity);
  require(principal <= repayment);
  commit();

  Borrower.pay([ [collateral, tok] ]);
  const fundBy = deadlineAfter(fundWindow);
  Loan.deadline.set(fundBy);
  Borrower.interact.deposited(getContract());
  commit();

  try {
    const [ [], kFund ] =
      call(Lender.fund)
        .pay(() => principal)
        .throwTimeout(absoluteTime(fundBy), null);
    const lender = this;
    transfer(principal).to(Borrower);
    kFund(null);
    const repayBy = deadlineAfter(maturity);
    Loan.deadline.set(repayBy);
    Loan.lender.set(lender);
    commit();

    try {
      const [ [], kRepay ] =
        call(Debtor.repay)
          .pay(() => repayment)
          .check(() => check(this == Borrower, "only the borrower"))
          .throwTimeout(absoluteTime(repayBy), null);
      transfer(repayment).to(lender);
      transfer(collateral, tok).to(Borrower);
      kRepay(null);
    } catch (_) {
      const [ [], kLiq ] = call(Anyone.liquidate);
      transfer(collateral, tok).to(lender);
      kLiq(null);
    }
  } catch (_) {
    const [ [], kCancel ] = call(Anyone.cancel);
    transfer(collateral, tok).to(Borrower);
    kCancel(null);
  }
  commit();
  exit();
});
