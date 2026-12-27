// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.26;

import "../Hunt.sol";

// Accounts join a village.
contract Adapter is Hunt {
    // Deploys the targets: Anvil's first account.
    address constant host = 0xf39Fd6e51aad88F6F4ce6aB8827279cffFb92266;
    address constant a = address(0xA11CE);
    address constant b = address(0xB0B);
    address constant c = address(0xCA401);

    mapping(address => bool) joined;

    function attach() internal override {
        actor(host, false);
        actor(a, false);
        actor(b, false);
        actor(c, false);
        deployModel(host, 0, abi.encode(0));
    }

    function act(uint256 word) internal override {
        address who = actors[pick(word, 0, 4)];
        if (joined[who]) when("it has already joined");
        if (both(who, 0, sig("join()"), sig("Villager_join()"), true)) joined[who] = true;
    }

    function sig(string memory s) private pure returns (bytes memory) {
        return abi.encodeWithSignature(s);
    }
}
