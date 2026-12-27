// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.26;

import "../Hunt.sol";

// Each account holds one item, which is worth points.
contract Adapter is Hunt {
    // Deploys the targets: Anvil's first account.
    address constant host = 0xf39Fd6e51aad88F6F4ce6aB8827279cffFb92266;
    address constant a = address(0xA11CE);
    address constant b = address(0xB0B);

    mapping(address => bool) potion;
    mapping(address => uint256) taken;
    mapping(address => uint256) left;

    function attach() internal override {
        actor(a, false);
        actor(b, false);
        deployModel(host, 0, abi.encode(0));
    }

    // Taking an item answers nothing. `points` is a view on the contract; the
    // model has `use`, which also uses up a dose.
    function act(uint256 word) internal override {
        address who = actors[pick(word, 0, 2)];
        uint256 k = pick(word, 1, 3);
        uint256 n = amount(word, 2, 3);
        if (k == 0) {
            if (
                both(
                    who,
                    0,
                    abi.encodeWithSignature("takePotion(uint256)", n),
                    abi.encodeWithSignature("Player_takePotion(uint256)", n),
                    false
                )
            ) (potion[who], taken[who], left[who]) = (true, n, n);
        } else if (k == 1) {
            if (
                both(
                    who,
                    0,
                    abi.encodeWithSignature("takeSword(uint256)", n),
                    abi.encodeWithSignature("Player_takeSword(uint256)", n),
                    false
                )
            ) potion[who] = false;
        } else {
            if (potion[who] && taken[who] > 0 && left[who] == 0) when("the potion was used up");
            if (both(who, 0, sig("points()"), sig("Player_use()"), true) && potion[who] && left[who] > 0) left[who]--;
        }
    }

    function sig(string memory s) private pure returns (bytes memory) {
        return abi.encodeWithSignature(s);
    }
}
