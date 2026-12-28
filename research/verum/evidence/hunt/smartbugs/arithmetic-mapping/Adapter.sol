// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.26;

import "../Hunt.sol";

// Takes amounts off numbers.
contract Adapter is Hunt {
    // Deploys the targets: Anvil's first account.
    address constant host = 0xf39Fd6e51aad88F6F4ce6aB8827279cffFb92266;
    // Has code, and may call again when it is paid.
    address r;

    function attach() internal override {
        actor(host, true);
        actor(address(0xA11CE), false);
        actor(address(0xB0B), false);
        r = reenterer(false);
        deployModel(host, 0, abi.encode(0));
    }

    function act(uint256 word) internal override {
        (uint256 k, uint256 v) = (pick(word, 1, 3), amount(word, 2, 50));
        both(
            actors[pick(word, 0, 4)],
            0,
            abi.encodeWithSignature("init(uint256,uint256)", k, v),
            abi.encodeWithSignature("Anyone_start(uint256,uint256)", k, v),
            false
        );
    }
}
