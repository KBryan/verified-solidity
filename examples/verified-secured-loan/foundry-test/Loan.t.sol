// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.26;

// Runs the Reach-emitted contract (copied into src/ by run.sh) with collateral
// that returns `true`, returns nothing, and calls the sender and the recipient.
// No forge-std dependency: plain requires keep the scratch project offline.
import "./Actor.sol";

contract LoanTest {
    Vm constant vm = Vm(0x7109709ECfa91a80626fF3989D68f67F5b1DD12D);
    bytes constant deposit = abi.encodeWithSignature("_reachp_1((uint256))", 0);
    bytes constant fund = abi.encodeWithSignature("Lender_fund()");
    bytes constant repay = abi.encodeWithSignature("Debtor_repay()");
    bytes constant cancel = abi.encodeWithSignature("Anyone_cancel()");
    bytes constant liquidate = abi.encodeWithSignature("Anyone_liquidate()");
    TestToken tok;
    Actor borrower;
    Actor lender;
    address loan;

    // Lends 10 against 5 tokens, to be repaid as 12.
    function open(uint256 kind) internal {
        vm.roll(100);
        (tok, borrower, lender) = (new TestToken(), new Actor(), new Actor());
        vm.deal(address(borrower), 100);
        vm.deal(address(lender), 100);
        tok.mint(address(borrower), 5);
        loan = borrower.deploy(
            abi.encodePacked(
                vm.getCode("index.main.sol:ReachContract"),
                abi.encode(uint256(0), address(tok), uint256(5), uint256(10), uint256(12), uint256(10), uint256(50))
            )
        );
        borrower.approve(tok, loan);
        tok.set(kind % 2 == 0 ? TestToken.Returns.True : TestToken.Returns.Nothing, kind >= 2);
        bytes[] memory again = new bytes[](5);
        (again[0], again[1], again[2], again[3], again[4]) = (deposit, fund, repay, cancel, liquidate);
        borrower.arm(loan, again);
        lender.arm(loan, again);
        require(borrower.run(loan, 0, deposit), "deposit");
        require(tok.balanceOf(loan) == 5, "deposited");
    }

    function lend() internal {
        require(lender.run(loan, 10, fund), "fund");
        require(address(borrower).balance == 110 && loan.balance == 0, "funded");
    }

    function check(uint256 kind, uint256 borrowerTok, uint256 borrowerETH, uint256 lenderTok, uint256 lenderETH)
        internal
        view
    {
        require(tok.balanceOf(address(borrower)) == borrowerTok && address(borrower).balance == borrowerETH, "borrower");
        require(tok.balanceOf(address(lender)) == lenderTok && address(lender).balance == lenderETH, "lender");
        require(tok.balanceOf(loan) == 0 && loan.balance == 0, "left in the contract");
        require(borrower.entered() == 0 && lender.entered() == 0, "entered again");
        require((borrower.tried() > 0) == (kind >= 2), "hooks");
    }

    function test_repaid() public {
        for (uint256 kind = 0; kind < 4; kind++) {
            open(kind);
            lend();
            require(!lender.run(loan, 12, repay), "repaid by the wrong account");
            require(!lender.run(loan, 0, liquidate), "liquidated early");
            require(borrower.run(loan, 12, repay), "repay");
            check(kind, 5, 98, 0, 102);
        }
    }

    function test_liquidated() public {
        for (uint256 kind = 0; kind < 4; kind++) {
            open(kind);
            lend();
            vm.roll(200);
            require(!borrower.run(loan, 12, repay), "repaid late");
            require(borrower.run(loan, 0, liquidate), "liquidate");
            check(kind, 0, 110, 5, 90);
        }
    }

    function test_cancelled() public {
        for (uint256 kind = 0; kind < 4; kind++) {
            open(kind);
            require(!borrower.run(loan, 0, cancel), "cancelled early");
            vm.roll(200);
            require(!lender.run(loan, 10, fund), "funded late");
            require(lender.run(loan, 0, cancel), "cancel");
            check(kind, 5, 100, 0, 100);
        }
    }

    // The repayment is undone with the transfer.
    function test_a_token_that_returns_false_moves_nothing() public {
        open(0);
        lend();
        tok.set(TestToken.Returns.False, false);
        require(!borrower.run(loan, 12, repay), "repaid");
        require(address(borrower).balance == 110 && tok.balanceOf(loan) == 5, "moved");
        tok.set(TestToken.Returns.True, false);
        require(borrower.run(loan, 12, repay), "the contract is stuck");
    }
}
