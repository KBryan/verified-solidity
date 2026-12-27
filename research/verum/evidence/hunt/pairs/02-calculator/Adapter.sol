// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.26;

import "../Hunt.sol";

// The average of two numbers.
contract Adapter is Hunt {
    // Deploys the targets: Anvil's first account.
    address constant host = 0xf39Fd6e51aad88F6F4ce6aB8827279cffFb92266;
    address constant a = address(0xA11CE);

    function attach() internal override {
        actor(a, false);
        deployModel(host, 0, abi.encode(0));
    }

    function act(uint256 word) internal override {
        uint256 x = amount(word, 0, type(uint256).max);
        uint256 y = amount(word, 2, type(uint256).max);
        both(
            a,
            0,
            abi.encodeWithSignature("average(uint256,uint256)", x, y),
            abi.encodeWithSignature("Calc_average(uint256,uint256)", x, y),
            true
        );
    }
}
