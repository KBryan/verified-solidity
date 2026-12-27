// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.26;

import "../Hunt.sol";

// A health bar: anyone can hit, or drink a potion.
contract Adapter is Hunt {
    // Deploys the targets: Anvil's first account.
    address constant host = 0xf39Fd6e51aad88F6F4ce6aB8827279cffFb92266;
    address constant a = address(0xA11CE);
    address constant b = address(0xB0B);

    function attach() internal override {
        actor(a, false);
        actor(b, false);
        deployModel(host, 0, abi.encode(0));
    }

    function act(uint256 word) internal override {
        address who = actors[pick(word, 0, 2)];
        if (pick(word, 1, 2) == 0) {
            uint256 n = amount(word, 2, 100);
            both(who, 0, abi.encodeWithSignature("hit(uint256)", n), abi.encodeWithSignature("Player_hit(uint256)", n), true);
        } else {
            uint256 n = amount(word, 2, 50);
            if (n > 50) when("the potion is over 50");
            both(
                who, 0, abi.encodeWithSignature("drink(uint256)", n), abi.encodeWithSignature("Player_drink(uint256)", n), true
            );
        }
    }
}
