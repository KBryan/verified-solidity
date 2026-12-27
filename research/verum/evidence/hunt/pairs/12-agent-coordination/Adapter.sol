// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.26;

import "../Hunt.sol";

// The host pays two workers, once both have accepted.
contract Adapter is Hunt {
    // Deploys the targets: Anvil's first account.
    address constant host = 0xf39Fd6e51aad88F6F4ce6aB8827279cffFb92266;
    address constant a = address(0xA11CE);
    address constant b = address(0xB0B);
    address constant c = address(0xCA401);

    uint256 constant SHARE = 10;
    uint256 constant DEADLINE = 100;

    function attach() internal override {
        actor(host, true);
        // The workers.
        actor(a, true);
        actor(b, true);
        actor(c, false);
        deployModel(host, 2 * SHARE, abi.encode(0, a, b, SHARE, DEADLINE));
    }

    function act(uint256 word) internal override {
        wait(pick(word, 7, 4) == 0 ? pick(word, 8, 12) : 0, 0);
        address who = actors[pick(word, 0, 4)];
        uint256 k = pick(word, 1, 4);
        if (k == 0) {
            both(who, 0, sig("accept()"), sig("Worker_accept()"), true);
        } else if (k == 1) {
            both(who, 0, sig("execute()"), sig("Agent_execute()"), false);
        } else if (k == 2) {
            both(who, 0, sig("cancel()"), sig("Agent_cancel()"), false);
        } else {
            if (who != host) when("a stranger closes");
            both(who, 0, sig("expire()"), timed("_reachp_3((uint256))"), false);
        }
    }

    function sig(string memory s) private pure returns (bytes memory) {
        return abi.encodeWithSignature(s);
    }

    function timed(string memory s) private pure returns (bytes memory) {
        return abi.encodeWithSignature(s, 0);
    }
}
