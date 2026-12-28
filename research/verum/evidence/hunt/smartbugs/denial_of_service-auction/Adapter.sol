// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.26;

import "../Hunt.sol";

// The highest bid leads, and the one before gets its money back.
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
        uint256 n = amount(word, 1, target.balance);
        if (n > 1 ether) n = 1 ether;
        if (pick(word, 3, 3) == 0) {
            uint256 m = n + pick(word, 4, 3);
            reenter(r, m, call("bid()"), call("Bidder_bid(uint256)", m), false);
            when("from inside");
        }
        both(actors[pick(word, 0, 4)], n, call("bid()"), call("Bidder_bid(uint256)", n), false);
    }

    function call(string memory f) private pure returns (bytes memory) {
        return abi.encodeWithSignature(f);
    }

    function call(string memory f, uint256 x) private pure returns (bytes memory) {
        return abi.encodeWithSignature(f, x);
    }
}
