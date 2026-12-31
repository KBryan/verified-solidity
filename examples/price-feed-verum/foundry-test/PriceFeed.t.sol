// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.26;

// What the sale does with each kind of answer from the feed, and what the feed
// can do while it is being called. The verifier says nothing about the feed.

interface Vm {
    function deal(address who, uint256 balance) external;
    function prank(address sender) external;
    function getCode(string calldata artifact) external view returns (bytes memory);
}

contract Feed {
    uint256 answer;

    constructor(uint256 a) {
        answer = a;
    }

    function price() external view returns (uint256) {
        return answer;
    }
}

contract BrokenFeed {
    function price() external pure returns (uint256) {
        revert("no price today");
    }
}

contract SilentFeed {
    function price() external pure {}
}

// Calls the sale back while the sale waits for the price.
contract ReentrantFeed {
    bool public tried;
    bool public entered;
    bool public viewWorked;

    receive() external payable {}

    function price() external returns (uint256) {
        tried = true;
        (entered,) = msg.sender.call{value: 1}(abi.encodeWithSignature("Buyer_buy(uint256)", uint256(1)));
        (viewWorked,) = msg.sender.staticcall(abi.encodeWithSignature("Sale_feed()"));
        return 1;
    }
}

contract PriceFeedTest {
    Vm constant vm = Vm(address(uint160(uint256(keccak256("hevm cheat code")))));
    address constant seller = address(0x5E11E4);
    address constant buyer = address(0xB0B);
    address app;

    function start(address feed) internal {
        bytes memory code = abi.encodePacked(vm.getCode("index.main.sol:ReachContract"), abi.encode(0, feed));
        vm.prank(seller);
        address a;
        assembly {
            a := create(0, add(code, 0x20), mload(code))
        }
        require(a != address(0), "deploy");
        app = a;
        vm.deal(seller, 0);
        vm.deal(buyer, 100);
    }

    function buy(uint256 most) internal returns (bool ok, uint256 price) {
        bytes memory ret;
        vm.prank(buyer);
        (ok, ret) = app.call{value: most}(abi.encodeWithSignature("Buyer_buy(uint256)", most));
        if (ok) price = abi.decode(ret, (uint256));
    }

    function refused(uint256 most) internal {
        (bool ok,) = buy(most);
        require(!ok, "refused");
        require(buyer.balance == 100 && seller.balance == 0 && app.balance == 0, "nothing moved");
    }

    function testPaysThePriceAndGivesChange() public {
        start(address(new Feed(30)));
        (bool ok, uint256 price) = buy(50);
        require(ok && price == 30, "bought at the price of the feed");
        require(seller.balance == 30 && buyer.balance == 70 && app.balance == 0, "price and change");
    }

    function testAcceptsExactlyTheMost() public {
        start(address(new Feed(50)));
        (bool ok,) = buy(50);
        require(ok && seller.balance == 50 && buyer.balance == 50, "no change left");
    }

    function testRefusesAPriceAboveTheMost() public {
        start(address(new Feed(51)));
        refused(50);
    }

    function testRefusesTheLargestPrice() public {
        start(address(new Feed(type(uint256).max)));
        refused(50);
    }

    function testAFeedThatRevertsStopsTheSale() public {
        start(address(new BrokenFeed()));
        refused(50);
    }

    function testAFeedWithoutAnAnswerStopsTheSale() public {
        start(address(new SilentFeed()));
        refused(50);
    }

    function testAnAddressWithoutCodeStopsTheSale() public {
        start(address(0xDEAD0000));
        refused(50);
    }

    function testTheFeedCannotStartAStepButCanReadAView() public {
        ReentrantFeed feed = new ReentrantFeed();
        vm.deal(address(feed), 1);
        start(address(feed));
        (bool ok,) = buy(50);
        require(ok && feed.tried(), "the feed was asked");
        require(!feed.entered(), "it could not buy during the call");
        require(feed.viewWorked(), "it could read a view");
        require(seller.balance == 1 && buyer.balance == 99, "one sale");
    }
}
