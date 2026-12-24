// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.26;

// Runs the Reach-emitted contract (copied into src/ by run.sh) with tokens that
// return `true`, return nothing, and call the sender and the recipient.
// No forge-std dependency: plain requires keep the scratch project offline.
import "./Actor.sol";

contract SwapTest {
    Vm constant vm = Vm(0x7109709ECfa91a80626fF3989D68f67F5b1DD12D);
    bytes constant deposit = abi.encodeWithSignature("_reachp_1((uint256))", 0);
    bytes constant accept = abi.encodeWithSignature("Taker_accept()");
    bytes constant refund = abi.encodeWithSignature("Anyone_refund()");
    TestToken a;
    TestToken b;
    Actor maker;
    Actor taker;
    address swap;

    // Four kinds of token: whether they return nothing, and whether they call.
    function open(uint256 kind) internal {
        vm.roll(100);
        (a, b, maker, taker) = (new TestToken(), new TestToken(), new Actor(), new Actor());
        a.mint(address(maker), 5);
        b.mint(address(taker), 7);
        swap = maker.deploy(
            abi.encodePacked(
                vm.getCode("index.main.sol:ReachContract"),
                abi.encode(uint256(0), address(a), uint256(5), address(b), uint256(7), address(taker), uint256(10))
            )
        );
        maker.approve(a, swap);
        taker.approve(b, swap);
        TestToken.Returns r = kind % 2 == 0 ? TestToken.Returns.True : TestToken.Returns.Nothing;
        a.set(r, kind >= 2);
        b.set(r, kind >= 2);
        bytes[] memory again = new bytes[](3);
        (again[0], again[1], again[2]) = (deposit, accept, refund);
        maker.arm(swap, again);
        taker.arm(swap, again);
        require(maker.run(swap, 0, deposit), "deposit");
        require(a.balanceOf(swap) == 5 && a.balanceOf(address(maker)) == 0, "deposited");
    }

    function check(uint256 kind, uint256 makerA, uint256 makerB, uint256 takerA, uint256 takerB) internal view {
        require(a.balanceOf(address(maker)) == makerA && b.balanceOf(address(maker)) == makerB, "maker");
        require(a.balanceOf(address(taker)) == takerA && b.balanceOf(address(taker)) == takerB, "taker");
        require(a.balanceOf(swap) == 0 && b.balanceOf(swap) == 0, "left in the contract");
        require(maker.entered() == 0 && taker.entered() == 0, "entered again");
        require((maker.tried() > 0) == (kind >= 2), "hooks");
    }

    function test_swap() public {
        for (uint256 kind = 0; kind < 4; kind++) {
            open(kind);
            require(!maker.run(swap, 0, accept), "accepted by the wrong account");
            require(!maker.run(swap, 0, refund), "refunded early");
            require(taker.run(swap, 0, accept), "accept");
            check(kind, 0, 7, 5, 0);
            vm.roll(200);
            require(!maker.run(swap, 0, refund), "refunded after the swap");
        }
    }

    function test_refund() public {
        for (uint256 kind = 0; kind < 4; kind++) {
            open(kind);
            vm.roll(200);
            require(!taker.run(swap, 0, accept), "accepted late");
            require(taker.run(swap, 0, refund), "refund");
            check(kind, 5, 0, 0, 7);
        }
    }

    // One refused transfer undoes the other.
    function test_a_token_that_returns_false_moves_nothing() public {
        open(0);
        b.set(TestToken.Returns.False, false);
        require(!taker.run(swap, 0, accept), "accepted");
        require(a.balanceOf(swap) == 5 && b.balanceOf(address(taker)) == 7, "moved");
        b.set(TestToken.Returns.True, false);
        require(taker.run(swap, 0, accept), "the contract is stuck");
    }
}
