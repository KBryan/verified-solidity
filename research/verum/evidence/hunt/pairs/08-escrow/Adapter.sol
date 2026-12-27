// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.26;

import "../Hunt.sol";

// The host pays in, and decides before the deadline whether the seller gets it.
contract Adapter is Hunt {
    // Deploys the targets: Anvil's first account.
    address constant host = 0xf39Fd6e51aad88F6F4ce6aB8827279cffFb92266;
    address constant a = address(0xA11CE);
    address constant b = address(0xB0B);

    uint256 constant AMOUNT = 50;
    uint256 constant DEADLINE = 100;

    function attach() internal override {
        actor(host, true);
        // The seller.
        actor(b, false);
        actor(a, false);
        deployModel(host, AMOUNT, abi.encode(0, b, AMOUNT, DEADLINE));
    }

    function act(uint256 word) internal override {
        wait(pick(word, 7, 4) == 0 ? pick(word, 8, 12) : 0, 0);
        address who = actors[pick(word, 0, 3)];
        if (pick(word, 1, 2) == 0) {
            bool approved = pick(word, 2, 2) == 0;
            both(
                who,
                0,
                abi.encodeWithSignature("decide(bool)", approved),
                abi.encodeWithSignature("_reachp_1((uint256,bool))", 0, approved),
                false
            );
        } else {
            if (who != host) when("a stranger closes");
            both(who, 0, sig("expire()"), timed("_reachp_2((uint256))"), false);
        }
    }

    function sig(string memory s) private pure returns (bytes memory) {
        return abi.encodeWithSignature(s);
    }

    function timed(string memory s) private pure returns (bytes memory) {
        return abi.encodeWithSignature(s, 0);
    }
}
