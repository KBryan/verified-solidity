// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.26;

// Who wins the race, who is paid, and what the deadlines do. The generated
// struct names (T0, T3...) change when the program changes, so steps are called
// by signature. The first word of each step is the time of the state it
// expects; 0 means any.

interface Vm {
    function deal(address who, uint256 balance) external;
    function prank(address sender) external;
    function roll(uint256 blockNumber) external;
    function getCode(string calldata artifact) external view returns (bytes memory);
}

contract SaleTest {
    Vm constant vm = Vm(address(uint160(uint256(keccak256("hevm cheat code")))));
    address constant seller = address(0x5E11);
    address constant buyer = address(0xB0B);
    address constant other = address(0xCA401);
    uint256 constant PRICE = 200;
    // The numbers of the cases and of the verdicts, in alphabetical order.
    uint256 constant BUY = 0;
    uint256 constant WITHDRAW = 1;
    uint256 constant DISCOUNT = 0;
    uint256 constant KEEP = 1;
    uint256 constant RETURN = 2;
    address app;

    function create(uint256 price, uint256 buyBy, uint256 judgeBy) internal returns (address a) {
        bytes memory code =
            abi.encodePacked(vm.getCode("index.main.sol:ReachContract"), abi.encode(0, price, buyBy, judgeBy));
        vm.prank(seller);
        assembly {
            a := create(0, add(code, 0x20), mload(code))
        }
    }

    function start() internal {
        app = create(PRICE, block.number + 10, block.number + 20);
        require(app != address(0), "deploy");
    }

    function call(address who, uint256 value, bytes memory data) internal returns (bool ok) {
        vm.deal(who, who.balance + value);
        vm.prank(who);
        (ok,) = app.call{value: value}(data);
        if (!ok) vm.deal(who, who.balance - value);
    }

    function race(address who, uint256 value, uint256 which) internal returns (bool) {
        return call(who, value, abi.encodeWithSignature("_reachp_1((uint256,(uint8,bool,bool)))", 0, which, false, false));
    }

    function judge(address who, uint256 verdict, uint256 bps) internal returns (bool) {
        return call(
            who,
            0,
            abi.encodeWithSignature("_reachp_3((uint256,(uint8,(uint256),bool,bool)))", 0, verdict, bps, false, false)
        );
    }

    function late(address who, string memory step) internal returns (bool) {
        return call(who, 0, abi.encodeWithSignature(step, 0));
    }

    function paid(uint256 toSeller, uint256 toBuyer) internal view {
        require(seller.balance == toSeller && buyer.balance == toBuyer && app.balance == 0, "who is paid");
    }

    function test_the_seller_withdraws_first() public {
        start();
        require(!race(other, 0, WITHDRAW), "somebody else withdrew the offer");
        require(race(seller, 0, WITHDRAW), "withdraw");
        require(!race(buyer, PRICE, BUY), "bought after it was withdrawn");
        paid(0, 0);
    }

    function test_a_buyer_pays_first() public {
        start();
        require(!race(buyer, PRICE - 1, BUY), "paid too little");
        require(race(buyer, PRICE, BUY), "buy");
        require(!race(seller, 0, WITHDRAW), "withdrawn after it was bought");
        require(!race(other, PRICE, BUY), "bought twice");
        require(!judge(other, RETURN, 0) && !judge(seller, KEEP, 0), "somebody else judged");
        require(judge(buyer, KEEP, 0), "judge");
        paid(PRICE, 0);
        require(!judge(buyer, RETURN, 0), "judged twice");
    }

    function test_the_item_is_returned() public {
        start();
        race(buyer, PRICE, BUY);
        require(judge(buyer, RETURN, 0), "judge");
        paid(0, PRICE);
    }

    function testFuzz_a_discount_is_at_most_half(uint256 bps) public {
        start();
        race(buyer, PRICE, BUY);
        require(judge(buyer, DISCOUNT, bps), "judge");
        uint256 off = PRICE * (bps <= 5000 ? bps : 5000) / 10000;
        paid(PRICE - off, off);
    }

    function test_nobody_buys() public {
        start();
        require(!late(seller, "_reachp_2((uint256))"), "too early");
        vm.roll(block.number + 10);
        require(!race(buyer, PRICE, BUY), "too late to buy");
        require(late(seller, "_reachp_2((uint256))"), "the seller ends it");
        paid(0, 0);
    }

    // Without the deadline, a silent buyer would lock the price.
    function test_a_silent_buyer_pays_in_full() public {
        start();
        race(buyer, PRICE, BUY);
        require(!late(seller, "_reachp_4((uint256))"), "too early");
        vm.roll(block.number + 20);
        require(!judge(buyer, RETURN, 0), "too late to judge");
        require(!late(other, "_reachp_4((uint256))"), "somebody else ended it");
        require(late(seller, "_reachp_4((uint256))"), "the seller ends it");
        paid(PRICE, 0);
    }

    function test_what_the_seller_may_offer() public {
        uint256 n = block.number;
        require(create(PRICE, n + 10, n + 10) == address(0), "no time to judge");
        require(create(type(uint256).max, n + 10, n + 20) == address(0), "the price is too large");
        require(create(type(uint256).max / 10000, n + 10, n + 20) != address(0), "the largest price");
    }
}
