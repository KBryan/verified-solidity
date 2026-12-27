// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.26;

import "../Hunt.sol";

// For the treasuries in research/verum/evidence/solidity-tools/contracts/
// 10-multisig-treasury, which three owners share. The model is
// examples/verum/10-multisig-treasury.
contract Adapter is Hunt {
    address constant a = address(0xA11CE);
    address constant b = address(0xB0B);
    address constant c = address(0xCA401);
    address constant stranger = address(0x57A46E5);

    uint256 funds;
    uint256 count;
    // The last proposal, and whether it still waits for an approval.
    address payee = stranger;
    uint256 value;
    bool waiting;

    function attach() internal override {
        actor(a, true);
        actor(b, true);
        actor(c, true);
        actor(stranger, false);
        deployModel(a, 0, abi.encode(0, a, b, c));
    }

    function act(uint256 word) internal override {
        address who = actors[pick(word, 0, 4)];
        uint256 k = pick(word, 1, 3);
        if (k == 0) {
            uint256 n = pick(word, 2, 100);
            if (both(who, n, sig("deposit()"), abi.encodeWithSignature("Anyone_deposit(uint256)", n), true)) {
                funds += n;
            }
        } else if (k == 1) {
            address to = actors[pick(word, 2, 4)];
            uint256 n = amount(word, 3, funds);
            if (
                both(
                    who,
                    0,
                    abi.encodeWithSignature("propose(address,uint256)", to, n),
                    abi.encodeWithSignature("Owner_propose(address,uint256)", to, n),
                    true
                )
            ) {
                (count, payee, value, waiting) = (count + 1, to, n, true);
            }
        } else if (!waiting) {
            skip("approve when nothing is proposed: the model accepts it from an owner and changes nothing");
        } else {
            // Usually the payment that was proposed; sometimes another one.
            uint256 id = pick(word, 2, 8) == 0 ? count - 1 : count;
            address to = pick(word, 3, 8) == 0 ? actors[pick(word, 4, 4)] : payee;
            uint256 n = pick(word, 5, 8) == 0 ? amount(word, 6, value) : value;
            if (
                both(
                    who,
                    0,
                    abi.encodeWithSignature("approve(uint256,address,uint256)", id, to, n),
                    abi.encodeWithSignature("Owner_approve(uint256,address,uint256)", id, to, n),
                    true
                )
            ) {
                (funds, waiting) = (funds - n, false);
            }
        }
    }

    function sig(string memory s) private pure returns (bytes memory) {
        return abi.encodeWithSignature(s);
    }
}
