// SPDX-License-Identifier: Apache-2.0
pragma solidity 0.8.26;

contract BadCalculator {
    function average(uint256 a, uint256 b) external pure returns (uint256) {
        return (a + b) / 2;
    }
}
