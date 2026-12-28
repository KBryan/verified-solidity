// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.26;

import "../Hunt.sol";

// Says that it supports the token, as the target asks of who calls it.
contract Supports {
    function supportsToken() external pure returns (bytes32) {
        return keccak256("Nu Token");
    }
}

// Whoever has no tokens can have 20, once.
contract Adapter is Hunt {
    function attach() internal override {
        actor(address(0xA11CE), false);
        actor(address(new Supports()), false);
        actor(address(new Supports()), false);
        reenterer(false);
        deployModel(address(0xA11CE), 0, abi.encode(0));
    }

    function look() internal override {
        for (uint256 i = 0; i < actors.length; i++) {
            same(
                abi.encodeWithSignature("tokenBalance(address)", actors[i]),
                abi.encodeWithSignature("Drop_tokens(address)", actors[i])
            );
        }
    }

    function act(uint256 word) internal override {
        uint256 i = pick(word, 0, 4);
        if (i == 0 || i == 3) when("does not support the token");
        both(actors[i], 0, abi.encodeWithSignature("airDrop()"), abi.encodeWithSignature("Holder_claim()"), false);
    }
}
