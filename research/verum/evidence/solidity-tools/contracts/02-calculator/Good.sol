// SPDX-License-Identifier: Apache-2.0
pragma solidity 0.8.26;

contract GoodCalculator {
    function average(uint256 a, uint256 b) external pure returns (uint256) {
        (uint256 low, uint256 high) = a < b ? (a, b) : (b, a);
        return low + (high - low) / 2;
    }
}
