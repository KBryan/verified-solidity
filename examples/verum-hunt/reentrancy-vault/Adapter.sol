// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.26;

import "../Hunt.sol";

// For vaults where anyone can deposit ether, and withdraw all that they have in
// it: the two in research/verum/evidence/solidity-tools/contracts/control, and
// Allows.sol.
contract Adapter is Hunt {
    address constant a = address(0xA11CE);
    address constant b = address(0xB0B);
    // Has code, and makes another call when it is paid.
    address r;

    function attach() internal override {
        actor(a, false);
        actor(b, false);
        r = reenterer(false);
        deployModel(a, 0, abi.encode(0));
    }

    function look() internal override {
        for (uint256 i = 0; i < actors.length; i++) {
            same(
                abi.encodeWithSignature("balances(address)", actors[i]),
                abi.encodeWithSignature("Vault_balances(address)", actors[i])
            );
        }
    }

    // The target's functions return nothing, so there are no answers to compare.
    function act(uint256 word) internal override {
        address who = actors[pick(word, 0, 3)];
        uint256 n = pick(word, 2, 100);
        if (pick(word, 1, 2) == 0) {
            both(who, n, deposit(), modelDeposit(n), false);
            return;
        }
        uint256 k = pick(word, 3, 3);
        if (who == r && k == 1) reenter(r, 0, withdraw(), modelWithdraw(), false);
        if (who == r && k == 2) reenter(r, n, deposit(), modelDeposit(n), false);
        both(who, 0, withdraw(), modelWithdraw(), false);
    }

    function deposit() private pure returns (bytes memory) {
        return abi.encodeWithSignature("deposit()");
    }

    function withdraw() private pure returns (bytes memory) {
        return abi.encodeWithSignature("withdraw()");
    }

    function modelDeposit(uint256 n) private pure returns (bytes memory) {
        return abi.encodeWithSignature("Saver_deposit(uint256)", n);
    }

    function modelWithdraw() private pure returns (bytes memory) {
        return abi.encodeWithSignature("Saver_withdraw()");
    }
}
