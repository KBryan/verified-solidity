// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.26;

import "../Hunt.sol";

// Owners add and remove owners, and take the money.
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
        address who = actors[pick(word, 0, 4)];
        address other = actors[pick(word, 2, 4)];
        uint256 k = pick(word, 1, 4);
        uint256 n = pick(word, 3, 100);
        if (k == 0) both(who, n, plain(word), call("Anyone_deposit(uint256)", n), false);
        if (k == 1) both(who, 0, call("newOwner(address)", other), call("Anyone_newOwner(address)", other), false);
        if (k == 2) both(who, 0, call("deleteOwner(address)", other), call("Anyone_deleteOwner(address)", other), false);
        if (k == 3) {
            if (who == r && pick(word, 4, 2) == 0) {
                reenter(r, 0, call("withdrawAll()"), call("Anyone_withdrawAll()"), false);
                when("from inside");
            }
            both(who, 0, call("withdrawAll()"), call("Anyone_withdrawAll()"), false);
        }
    }

    // Without data, or with that of a function that it does not have.
    function plain(uint256 word) private pure returns (bytes memory) {
        return pick(word, 7, 3) == 0 ? bytes(hex"99999999") : bytes("");
    }

    function call(string memory f) private pure returns (bytes memory) {
        return abi.encodeWithSignature(f);
    }

    function call(string memory f, uint256 x) private pure returns (bytes memory) {
        return abi.encodeWithSignature(f, x);
    }

    function call(string memory f, address x) private pure returns (bytes memory) {
        return abi.encodeWithSignature(f, x);
    }
}
