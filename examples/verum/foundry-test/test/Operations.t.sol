// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.26;

import "./Playground.t.sol";

// What ../operations.verum must do, worked out by hand from the language
// reference. A compiler that ignored a `delete` would pass every other test.
contract OperationsTest is Playground {
    uint256 constant fee = 7;

    function setUp() public {
        deploy("operations", 0, abi.encode(0, fee));
    }

    function maths(string memory sig, uint256 a) internal returns (uint256) {
        (bool ok, bytes memory ret) = attempt(alice, 0, abi.encodeWithSignature(sig, a));
        require(ok, sig);
        return abi.decode(ret, (uint256));
    }

    function maths(string memory sig, uint256 a, uint256 b) internal returns (uint256) {
        (bool ok, bytes memory ret) = attempt(alice, 0, abi.encodeWithSignature(sig, a, b));
        require(ok, sig);
        return abi.decode(ret, (uint256));
    }

    function look(string memory sig, address who) internal view returns (uint256) {
        (bool ok, bytes memory ret) = app.staticcall(abi.encodeWithSignature(sig, who));
        require(ok, sig);
        return abi.decode(ret, (uint256));
    }

    function join(address who, uint256 score) internal returns (bool ok) {
        (ok,) = attempt(who, fee, abi.encodeWithSignature("Member_join(uint256)", score));
    }

    function leave(address who) internal returns (bool ok) {
        (ok,) = attempt(who, 0, abi.encodeWithSignature("Member_leave()"));
    }

    function test_leaving_deletes_the_entry() public {
        require(join(alice, 0) && join(bob, 9), "join");
        require(look("Club_isMember(address)", alice) == 1, "a score of 0 is an entry");
        require(!join(alice, 3), "joined twice");
        require(leave(alice), "leave");
        require(look("Club_isMember(address)", alice) == 0, "still a member");
        require(!leave(alice), "left twice");
        (bool ok,) = attempt(alice, 0, abi.encodeWithSignature("Member_score()"));
        require(!ok, "a score without being a member");
        require(look("Club_scoreOf(address)", bob) == 9, "someone else was deleted");
        require(join(alice, 4) && look("Club_scoreOf(address)", alice) == 4, "join again");
    }

    function test_the_fee_goes_to_the_last_to_join() public {
        require(join(alice, 1) && host.balance == fee, "the first fee");
        uint256 before = alice.balance;
        require(join(bob, 1) && alice.balance == before + fee && app.balance == 0, "the second fee");
        before = host.balance;
        require(leave(bob) && join(bob, 2) && host.balance == before + fee, "back again");
    }

    function change(uint256 to) internal returns (uint256) {
        (bool ok, bytes memory ret) = attempt(alice, 0, abi.encodeWithSignature("Member_change(uint256)", to));
        require(ok, "change");
        return abi.decode(ret, (uint256));
    }

    function test_each_branch_of_an_if_runs() public {
        require(join(alice, 4), "join");
        require(change(9) == 9 && change(9) == 8 && change(1) == 7, "up and down");
        require(change(0) == 0 && look("Club_isMember(address)", alice) == 0, "out");
    }

    function test_the_first_arm_that_matches_runs() public {
        string memory c = "Maths_circle(uint256)";
        require(maths(c, 0) == 1 && maths(c, 100) == 2 && maths(c, 101) == 2, "circle");
        require(maths(c, 10) == 3 && maths(c, 99) == 103 && maths(c, 1) == 5, "circle with a guard");
        string memory b = "Maths_box(uint256,uint256)";
        require(maths(b, 0, 0) == 5 && maths(b, 3, 3) == 15 && maths(b, 9, 9) == 87, "box");
        require(maths(b, 10, 10) == 7 && maths(b, 50, 1) == 7 && maths(b, 51, 51) == 8, "box with a guard");
        require(maths(b, 53, 9) == 39 && maths(b, 53, 10) == 8, "width before height");
        string memory g = "Maths_grade(uint256)";
        require(maths(g, 0) == 10 && maths(g, 16) == 11 && maths(g, 90) == 12 && maths(g, 89) == 9, "grade");
    }

    function test_comparison_and_remainder() public {
        string memory a = "Maths_atLeast(uint256,uint256)";
        require(maths(a, 4, 4) == 1 && maths(a, 5, 4) == 1 && maths(a, 3, 4) == 0, "atLeast");
        string memory r = "Maths_remainder(uint256,uint256)";
        require(maths(r, 17, 5) == 2 && maths(r, 5, 17) == 5 && maths(r, 6, 3) == 0, "remainder");
        (bool ok,) = attempt(alice, 0, abi.encodeWithSignature(r, 1, 0));
        require(!ok, "a remainder of a division by zero");
    }

    function test_the_fee_has_limits() public {
        require(look("Club_fee()", host) == fee, "the view");
        deploy("operations", 0, abi.encode(0, 5));
        deploy("operations", 0, abi.encode(0, 1000));
        noDeploy("operations", 0, abi.encode(0, 4));
        noDeploy("operations", 0, abi.encode(0, 1001));
    }
}
