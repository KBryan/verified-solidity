// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

// The compiler proves that the jar can pay every withdrawal. These tests are
// for what it does not prove: who is paid, how much, and who is refused.

interface ITipJar {
    function Visitor_tip(uint256 amount) external payable returns (uint256 total);
    function Admin_withdraw(uint256 amount) external returns (uint256 total);
}

// What the tests use of Foundry. forge-std has all of it, if you prefer that.
interface Vm {
    function deployCode(string calldata what, bytes calldata args) external returns (address);
    function deal(address who, uint256 wei_) external;
    function prank(address who) external;
    function expectRevert() external;
}

contract TipJarTest {
    Vm constant vm = Vm(address(uint160(uint256(keccak256("hevm cheat code")))));
    address constant VISITOR = address(0xA11CE);
    ITipJar jar;

    receive() external payable {}

    // This contract deploys, so it is the Owner. The argument of 0 means that
    // there is no limit on the block in which that happens.
    function setUp() public {
        jar = ITipJar(vm.deployCode("TipJar.main.sol:ReachContract", abi.encode(uint256(0))));
        vm.deal(VISITOR, type(uint256).max / 2);
    }

    function tip(uint256 amount) internal returns (uint256) {
        vm.prank(VISITOR);
        return jar.Visitor_tip{value: amount}(amount);
    }

    function testFuzz_ownerIsPaidWhatTheyWithdraw(uint128 tipped, uint128 withdrawn) public {
        if (withdrawn > tipped) (tipped, withdrawn) = (withdrawn, tipped);
        require(tip(tipped) == tipped, "the total after a tip");
        uint256 before = address(this).balance;
        require(jar.Admin_withdraw(withdrawn) == tipped - withdrawn, "the total after a withdrawal");
        require(address(this).balance == before + withdrawn, "what the owner got");
        require(address(jar).balance == tipped - withdrawn, "what the jar holds");
    }

    function test_tipsAddUp() public {
        tip(1 ether);
        require(tip(2 ether) == 3 ether, "the total of two tips");
    }

    function testFuzz_nobodyElseCanWithdraw(address caller) public {
        if (caller == address(this)) return;
        tip(1 ether);
        vm.prank(caller);
        vm.expectRevert();
        jar.Admin_withdraw(1 ether);
    }

    function test_cannotWithdrawMoreThanTheTotal() public {
        tip(1 ether);
        vm.expectRevert();
        jar.Admin_withdraw(1 ether + 1);
    }

    function test_theTipMustBeWhatWasSent() public {
        vm.prank(VISITOR);
        vm.expectRevert();
        jar.Visitor_tip{value: 1 ether}(2 ether);
    }
}
