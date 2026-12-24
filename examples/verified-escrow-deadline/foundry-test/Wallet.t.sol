// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.26;

// A buyer and a seller whose wallets write to storage, and call back, when they
// are paid.
import "./Wallet.sol";

interface VmCode {
    function getCode(string calldata) external returns (bytes memory);
    function deal(address, uint256) external;
    function warp(uint256) external;
}

contract EscrowWalletTest {
    VmCode constant vm = VmCode(0x7109709ECfa91a80626fF3989D68f67F5b1DD12D);
    bytes constant release = abi.encodeWithSignature("Buyer_release()");
    bytes constant refund = abi.encodeWithSignature("Anyone_refund()");
    Wallet seller;
    Wallet buyer;
    address escrow;

    function open(Wallet.Act act) internal {
        vm.warp(1000);
        (seller, buyer) = (new Wallet(), new Wallet());
        bytes memory code = vm.getCode("index.main.sol:ReachContract");
        escrow = seller.deploy(abi.encodePacked(code, abi.encode(uint256(0), uint256(10), uint256(100))), 0);
        vm.deal(address(buyer), 10);
        require(buyer.run(escrow, 10, abi.encodeWithSignature("Buyer_deposit()")), "deposit");
        bytes[] memory again = new bytes[](2);
        (again[0], again[1]) = (release, refund);
        seller.set(act, escrow, again, "Escrow_price()");
        buyer.set(act, escrow, again, "Escrow_price()");
    }

    function check(Wallet paid, bool attacked) internal view {
        require(address(paid).balance == 10 && escrow.balance == 0 && paid.received() == 1, "paid");
        require(paid.entered() == 0 && paid.viewed() == 0 && (paid.tried() > 0) == attacked, "entered again");
    }

    function test_release() public {
        for (uint256 i = 0; i < 2; i++) {
            open(i == 0 ? Wallet.Act.Store : Wallet.Act.Attack);
            require(buyer.run(escrow, 0, release), "release");
            check(seller, i == 1);
        }
    }

    function test_refund() public {
        for (uint256 i = 0; i < 2; i++) {
            open(i == 0 ? Wallet.Act.Store : Wallet.Act.Attack);
            vm.warp(1100);
            require(seller.run(escrow, 0, refund), "refund");
            check(buyer, i == 1);
        }
    }
}
