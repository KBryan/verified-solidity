// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.26;

import {ReachContract} from "../src/index.main.sol";

struct Pair { uint256 x; uint256 y; }
struct Flags { bool x; bool y; }

interface I {
    function Ops_one(uint256 i) external payable returns (uint256);
    function Ops_pair(uint256 i) external payable returns (Pair memory);
    function Ops_nested(uint256 i, uint256 j) external payable returns (Pair memory);
    function Ops_mapped(uint256 i) external payable returns (uint256[3] memory);
    function Ops_changed(uint256 i) external payable returns (uint256[3] memory);
    function Ops_also(uint256 i) external payable returns (Flags memory);
}

contract DeployTest {
    I c;

    function setUp() public {
        bytes memory code = abi.encodePacked(type(ReachContract).creationCode, abi.encode(uint256(0)));
        address a;
        assembly { a := create(0, add(code, 0x20), mload(code)) }
        require(a != address(0), "deploy failed");
        c = I(a);
    }

    function same(uint256[3] memory a, uint256 x, uint256 y, uint256 z) internal pure {
        require(a[0] == x && a[1] == y && a[2] == z, "wrong array");
    }

    function same(Pair memory p, uint256 x) internal pure {
        require(p.x == x && p.y == x, "wrong pair");
    }

    // Inside of the array

    function test_inside() public {
        require(c.Ops_one(1) == 20, "one");
        same(c.Ops_pair(1), 20);
        same(c.Ops_nested(1, 0), 20);
        same(c.Ops_nested(1, 9), 1);
        same(c.Ops_mapped(1), 20, 20, 20);
        same(c.Ops_changed(1), 10, 5, 30);
        Flags memory f = c.Ops_also(1);
        require(f.x && f.y, "also");
    }

    // Outside of it, the other branch is taken: the call must not fail.

    function test_one() public { require(c.Ops_one(9) == 7, "one"); }
    function test_pair() public { same(c.Ops_pair(9), 7); }
    function test_nested() public { same(c.Ops_nested(9, 0), 7); }
    function test_mapped() public { same(c.Ops_mapped(9), 10, 20, 30); }
    function test_changed() public { same(c.Ops_changed(9), 10, 20, 30); }
    function test_also() public {
        Flags memory f = c.Ops_also(9);
        require(!f.x && !f.y, "also");
    }
}
