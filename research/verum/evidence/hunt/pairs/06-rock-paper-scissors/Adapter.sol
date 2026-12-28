// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.26;

import "../Hunt.sol";

// The host commits to a hand, another account plays one, and the host opens it.
contract Adapter is Hunt {
    // Deploys the targets: Anvil's first account.
    address constant host = 0xf39Fd6e51aad88F6F4ce6aB8827279cffFb92266;
    address constant a = address(0xA11CE);
    address constant b = address(0xB0B);

    uint256 constant STAKE = 50;
    uint256 constant PLAY_BY = 100;
    uint256 constant OPEN_BY = 110;
    uint256 constant SALT = 777;
    address player;

    function attach() internal override {
        actor(host, true);
        actor(a, false);
        actor(b, false);
        deployModel(host, STAKE, abi.encode(0, keccak256(abi.encode(SALT, uint256(1))), STAKE, PLAY_BY, OPEN_BY));
    }

    function act(uint256 word) internal override {
        wait(pick(word, 7, 4) == 0 ? pick(word, 8, 12) : 0, 0);
        address who = actors[pick(word, 0, 3)];
        uint256 k = pick(word, 1, 4);
        if (k == 0) {
            uint256 x = pick(word, 2, 4);
            uint256 value = pick(word, 3, 8) == 0 ? amount(word, 4, STAKE) : STAKE;
            if (
                both(
                    who,
                    value,
                    abi.encodeWithSignature("play(uint256)", x),
                    abi.encodeWithSignature("_reachp_1((uint256,uint256))", 0, x),
                    false
                )
            ) player = who;
        } else if (k == 1) {
            if (pick(word, 2, 8) > 0) who = host;
            uint256 salt = pick(word, 3, 8) == 0 ? pick(word, 4, 9) : SALT;
            uint256 x = pick(word, 5, 8) == 0 ? pick(word, 6, 4) : 1;
            both(
                who,
                0,
                abi.encodeWithSignature("open(uint256,uint256)", salt, x),
                abi.encodeWithSignature("_reachp_3((uint256,uint256,uint256))", 0, salt, x),
                false
            );
        } else if (k == 2) {
            both(who, 0, sig("noPlay()"), timed("_reachp_2((uint256))"), false);
        } else {
            if (who != host && who != player) when("a stranger closes");
            both(who, 0, sig("noOpen()"), timed("_reachp_4((uint256))"), false);
        }
    }

    function sig(string memory s) private pure returns (bytes memory) {
        return abi.encodeWithSignature(s);
    }

    function timed(string memory s) private pure returns (bytes memory) {
        return abi.encodeWithSignature(s, 0);
    }
}
