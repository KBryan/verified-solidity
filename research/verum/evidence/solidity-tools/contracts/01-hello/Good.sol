// SPDX-License-Identifier: Apache-2.0
pragma solidity 0.8.26;

contract GoodHello {
    bytes12 public constant greeting = "Hello, Verum";
    bool waved;

    function wave() external returns (uint256) {
        require(!waved, "over");
        waved = true;
        return 42;
    }
}
