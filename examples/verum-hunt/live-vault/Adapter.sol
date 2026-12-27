// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.26;

import "../Hunt.sol";

// For a vault behind a proxy, which people already use. New accounts make the
// calls, and get their tokens from an account that has many.
contract Adapter is Hunt {
    // On the local chain of scripts/check-verum-hunt.sh.
    address constant COIN = 0x663F3ad617193148711d28f5334eE4Ed07016602;
    address constant RICH = 0x3C44CdDdB6a900fa2b585dd299e03d12FA4293BC;
    // Two who used the vault before, and what everybody had in it.
    address constant EARLIER = 0x70997970C51812dc3A010C7d01b50e0d17dc79C8;
    address constant EARLIER_TOO = 0x90F79bf6EB2c4f870365E785982E1f101E93b906;
    uint256 constant OTHERS = 1000;

    address constant a = address(0xA11CE);
    address constant b = address(0xB0B);
    uint256 constant EACH = 100;

    function attach() internal override {
        actor(a, false);
        actor(b, false);
        useToken(COIN, RICH, EACH);
        deployModel(a, 0, abi.encode(0, COIN, OTHERS));
        openModel(a, 0, OTHERS, abi.encodeWithSignature("_reachp_1((uint256))", 0));
    }

    function look() internal override {
        for (uint256 i = 0; i < actors.length; i++) {
            same(balanceOf(actors[i]), abi.encodeWithSignature("Vault_balanceOf(address)", actors[i]));
        }
        unchanged(balanceOf(EARLIER));
        unchanged(balanceOf(EARLIER_TOO));
    }

    function act(uint256 word) internal override {
        address who = actors[pick(word, 0, 2)];
        uint256 k = pick(word, 1, 3);
        uint256 n = amount(word, 2, EACH);
        if (k == 0) {
            both(who, 0, abi.encodeWithSignature("deposit(uint256)", n), abi.encodeWithSignature("Saver_deposit(uint256)", n), true);
        } else if (k == 1) {
            both(who, 0, abi.encodeWithSignature("withdraw(uint256)", n), abi.encodeWithSignature("Saver_withdraw(uint256)", n), true);
        } else {
            address to = actors[pick(word, 4, 2)];
            both(
                who,
                0,
                abi.encodeWithSignature("give(address,uint256)", to, n),
                abi.encodeWithSignature("Saver_give(address,uint256)", to, n),
                true
            );
        }
    }

    function balanceOf(address who) private pure returns (bytes memory) {
        return abi.encodeWithSignature("balanceOf(address)", who);
    }
}
