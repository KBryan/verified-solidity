// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.26;

import {ReachContract} from "../src/index.main.sol";

interface I {
    function inc(uint256 k) external payable returns (bool);
    function swap(uint256 k, uint256 n) external payable returns (uint256);
    function get(uint256 k) external view returns (uint256);
}

contract DeployTest {
    function deploy() internal returns (I) {
        bytes memory code = abi.encodePacked(type(ReachContract).creationCode, abi.encode(uint256(0)));
        address c;
        assembly { c := create(0, add(code, 0x20), mload(code)) }
        require(c != address(0), "deploy failed");
        return I(c);
    }

    // m[k] = fromSome(m[k], 25) % 1000 + 1: the read must see the key absent.
    function test_absentKeyUsesDefault() public {
        I c = deploy();
        c.inc(7);
        require(c.get(7) == 26, "absent key: expected 25 + 1");
        c.inc(7);
        require(c.get(7) == 27, "second inc");
    }

    // const old = fromSome(m[k], 0); m[k] = n; return old;
    function test_swapReturnsOldValue() public {
        I c = deploy();
        require(c.swap(3, 10) == 0, "first swap: expected 0");
        require(c.swap(3, 20) == 10, "second swap: expected 10");
        require(c.get(3) == 20, "stored value");
    }
}
