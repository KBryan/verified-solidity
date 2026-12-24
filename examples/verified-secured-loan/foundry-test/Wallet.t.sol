// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.26;

// The borrower and the lender have wallets that write to storage, and call
// back, when they are paid ether.
import "./TestToken.sol";
import "./Wallet.sol";

interface VmCode {
    function getCode(string calldata) external returns (bytes memory);
    function deal(address, uint256) external;
}

contract LoanWalletTest {
    VmCode constant vm = VmCode(0x7109709ECfa91a80626fF3989D68f67F5b1DD12D);
    bytes constant fund = abi.encodeWithSignature("Lender_fund()");
    bytes constant repay = abi.encodeWithSignature("Debtor_repay()");

    // Lends 10 against 5 tokens, to be repaid as 12.
    function test_wallets_are_paid() public {
        for (uint256 i = 0; i < 2; i++) {
            (TestToken tok, Wallet borrower, Wallet lender) = (new TestToken(), new Wallet(), new Wallet());
            vm.deal(address(borrower), 100);
            vm.deal(address(lender), 100);
            tok.mint(address(borrower), 5);
            address loan = borrower.deploy(
                abi.encodePacked(
                    vm.getCode("index.main.sol:ReachContract"),
                    abi.encode(uint256(0), address(tok), uint256(5), uint256(10), uint256(12), uint256(10), uint256(50))
                ),
                0
            );
            require(borrower.run(address(tok), 0, abi.encodeCall(TestToken.approve, (loan, 5))), "approve");
            require(borrower.run(loan, 0, abi.encodeWithSignature("_reachp_1((uint256))", 0)), "deposit");
            bytes[] memory again = new bytes[](4);
            (again[0], again[1]) = (fund, repay);
            (again[2], again[3]) = (abi.encodeWithSignature("Anyone_cancel()"), abi.encodeWithSignature("Anyone_liquidate()"));
            Wallet.Act act = i == 0 ? Wallet.Act.Store : Wallet.Act.Attack;
            borrower.set(act, loan, again, "Loan_deadline()");
            lender.set(act, loan, again, "Loan_deadline()");
            require(lender.run(loan, 10, fund) && address(borrower).balance == 110, "fund");
            require(borrower.run(loan, 12, repay) && address(lender).balance == 102, "repay");
            require(tok.balanceOf(address(borrower)) == 5 && loan.balance == 0, "collateral");
            require(borrower.received() == 1 && lender.received() == 1, "paid");
            require(borrower.entered() + lender.entered() == 0, "entered again");
            require(borrower.viewed() + lender.viewed() == 0, "a view was read during a payment");
            require(borrower.tried() == i && lender.tried() == i, "called back");
        }
    }
}
