// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.26;

import "../Hunt.sol";

// Says whether 2019 has begun. The chain is a little before that.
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
        wait(0, pick(word, 1, 200));
        both(actors[pick(word, 0, 4)], 0, call("isSaleFinished()"), call("Anyone_isSaleFinished()"), true);
    }

    function call(string memory f) private pure returns (bytes memory) {
        return abi.encodeWithSignature(f);
    }
}
