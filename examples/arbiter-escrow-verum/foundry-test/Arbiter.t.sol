// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.26;

// Only the arbiter that the seller named can decide, and the buyer gets the
// payment back if it has not decided by the deadline. Before the arbiter was
// bound with `Arbiter.set`, the buyer or the seller could decide for itself.

interface Vm {
    function deal(address who, uint256 balance) external;
    function prank(address sender) external;
    function roll(uint256 blockNumber) external;
    function getCode(string calldata artifact) external view returns (bytes memory);
}

struct Init {
    uint256 time;
    uint256 price;
    address arbiter;
    uint256 deadline;
}

struct Split {
    uint256 toSeller;
}

// 0 is Refund, 1 is Release, 2 is Split, in the order of the ABI's fields.
struct Decision {
    uint8 which;
    bool refund;
    bool release;
    Split split;
}

struct Decide {
    uint256 time;
    Decision decision;
}

struct Step {
    uint256 time;
}

interface Escrow {
    function _reachp_1(Step calldata) external payable returns (bool);
    function _reachp_2(Decide calldata) external payable returns (bool);
    function _reachp_3(Step calldata) external payable returns (bool);
    function _reachCurrentTime() external view returns (uint256);
}

contract ArbiterTest {
    Vm constant vm = Vm(address(uint160(uint256(keccak256("hevm cheat code")))));
    address constant seller = address(0x5E11E4);
    address constant buyer = address(0xB0B);
    address constant arbiter = address(0xA4B);
    uint256 constant price = 1 ether;
    uint256 deadline;
    Escrow app;

    function setUp() public {
        vm.deal(buyer, 10 ether);
        deadline = block.number + 100;
        bytes memory code = abi.encodePacked(
            vm.getCode("index.main.sol:ReachContract"), abi.encode(Init(0, price, arbiter, deadline))
        );
        vm.prank(seller);
        address a;
        assembly {
            a := create(0, add(code, 0x20), mload(code))
        }
        require(a != address(0), "deploy failed");
        app = Escrow(a);
        // A prank applies to the next call, so read the time first.
        uint256 t = app._reachCurrentTime();
        vm.prank(buyer);
        app._reachp_1{value: price}(Step(t));
    }

    function decide(address who, uint8 which, uint256 toSeller) internal returns (bool ok) {
        Decision memory d = Decision(which, false, false, Split(toSeller));
        uint256 t = app._reachCurrentTime();
        vm.prank(who);
        (ok,) = address(app).call(abi.encodeCall(Escrow._reachp_2, (Decide(t, d))));
    }

    function test_buyerCannotRefundItself() public {
        require(!decide(buyer, 0, 0), "the buyer decided");
        require(address(app).balance == price, "the payment moved");
    }

    function test_sellerCannotReleaseToItself() public {
        require(!decide(seller, 1, 0), "the seller decided");
        require(address(app).balance == price, "the payment moved");
    }

    function test_strangerCannotDecide() public {
        require(!decide(address(0xBAD), 2, price), "a stranger decided");
    }

    function test_arbiterSplits() public {
        require(decide(arbiter, 2, 0.25 ether), "the arbiter could not decide");
        require(seller.balance == 0.25 ether, "the seller's share");
        require(buyer.balance == 9.75 ether, "the buyer's share");
        require(address(app).balance == 0, "money was left");
    }

    function test_arbiterCannotSplitMoreThanThePrice() public {
        require(!decide(arbiter, 2, price + 1), "split more than the price");
    }

    function test_buyerIsRefundedAfterTheDeadline() public {
        vm.roll(deadline);
        require(!decide(arbiter, 1, 0), "the arbiter decided after the deadline");
        uint256 t = app._reachCurrentTime();
        vm.prank(buyer);
        app._reachp_3(Step(t));
        require(buyer.balance == 10 ether, "the buyer was not refunded");
        require(address(app).balance == 0, "money was left");
    }
}
