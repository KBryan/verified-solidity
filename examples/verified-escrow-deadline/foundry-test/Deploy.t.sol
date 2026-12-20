// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.26;

// Checks what the verifier does not: who is paid, and when.
// No forge-std dependency: plain requires keep the scratch project offline.
import {ReachContract, T4} from "../src/index.main.sol";

interface Vm {
    function deal(address who, uint256 balance) external;
    function prank(address sender) external;
    function warp(uint256 timestamp) external;
}

contract EscrowTest {
    Vm constant vm = Vm(address(uint160(uint256(keccak256("hevm cheat code")))));
    address constant seller = address(0x5E11E4);
    address constant buyer = address(0xB0B);
    ReachContract escrow;

    function setUp() public {
        vm.warp(1000);
        vm.deal(buyer, 1 ether);
        vm.prank(seller);
        // (time check, price, window): 0 disables the time check.
        escrow = new ReachContract(T4(0, 1 ether, 100));
        vm.prank(buyer);
        uint256 deadline = escrow.Buyer_deposit{value: 1 ether}();
        require(deadline == 1100, "deadline");
    }

    function succeeds(address who, string memory sig) internal returns (bool ok) {
        vm.prank(who);
        (ok,) = address(escrow).call(abi.encodeWithSignature(sig));
    }

    function test_release_pays_seller() public {
        vm.warp(1099);
        require(!succeeds(seller, "Buyer_release()"), "only the buyer releases");
        require(succeeds(buyer, "Buyer_release()"), "release");
        require(seller.balance == 1 ether && address(escrow).balance == 0, "seller paid");
    }

    function test_refund_pays_buyer() public {
        require(!succeeds(buyer, "Anyone_refund()"), "no refund before the deadline");
        vm.warp(1100);
        require(!succeeds(buyer, "Buyer_release()"), "no release after the deadline");
        require(succeeds(address(this), "Anyone_refund()"), "refund");
        require(buyer.balance == 1 ether && address(escrow).balance == 0, "buyer paid");
    }
}
