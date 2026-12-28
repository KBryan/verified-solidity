// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.26;

import "../Hunt.sol";

// Whoever pays 1 ether leads, and who has led for a day gets the pot.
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
        wait(0, pick(word, 1, 4) == 0 ? pick(word, 2, 50) * 1 hours : pick(word, 2, 50));
        uint256 k = pick(word, 3, 4);
        uint256 v = k == 0 ? pick(word, 4, 100) : k == 1 ? 1 ether - 1 : 1 ether + pick(word, 4, 100);
        both(actors[pick(word, 0, 4)], v, call("draw(uint256)", pick(word, 5, 256)), call("Player_draw(uint256)", v), false);
    }

    function call(string memory f, uint256 x) private pure returns (bytes memory) {
        return abi.encodeWithSignature(f, x);
    }
}
