// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.26;

import "../Hunt.sol";

// The host sells to the highest bid before the deadline.
contract Adapter is Hunt {
    // Deploys the targets: Anvil's first account.
    address constant host = 0xf39Fd6e51aad88F6F4ce6aB8827279cffFb92266;
    address constant a = address(0xA11CE);
    address constant b = address(0xB0B);

    uint256 constant RESERVE = 5;
    uint256 constant DEADLINE = 100;
    uint256 highest = RESERVE;

    function attach() internal override {
        actor(host, true);
        actor(a, false);
        actor(b, false);
        deployModel(host, 0, abi.encode(0, RESERVE, DEADLINE));
    }

    function act(uint256 word) internal override {
        wait(pick(word, 7, 4) == 0 ? pick(word, 8, 12) : 0, 0);
        address who = actors[pick(word, 0, 3)];
        if (pick(word, 1, 3) > 0) {
            uint256 n = amount(word, 2, highest);
            if (both(who, n, sig("bid()"), abi.encodeWithSignature("Bidder_bid(uint256)", n), false)) highest = n;
        } else {
            if (who != host) when("a stranger closes");
            both(who, 0, sig("close()"), timed("_reachp_3((uint256))"), false);
        }
    }

    function sig(string memory s) private pure returns (bytes memory) {
        return abi.encodeWithSignature(s);
    }

    function timed(string memory s) private pure returns (bytes memory) {
        return abi.encodeWithSignature(s, 0);
    }
}
