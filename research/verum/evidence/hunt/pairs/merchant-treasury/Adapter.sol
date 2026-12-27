// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.26;

import "../Hunt.sol";

// Anyone can pay in, and the host, who is the merchant, can spend.
contract Adapter is Hunt {
    // Deploys the targets: Anvil's first account.
    address constant host = 0xf39Fd6e51aad88F6F4ce6aB8827279cffFb92266;
    address constant a = address(0xA11CE);
    address constant b = address(0xB0B);

    uint256 treasury;

    function attach() internal override {
        actor(host, true);
        actor(a, false);
        actor(b, false);
        deployModel(host, 0, abi.encode(0));
    }

    function act(uint256 word) internal override {
        address who = actors[pick(word, 0, 3)];
        if (pick(word, 1, 2) == 0) {
            uint256 n = pick(word, 2, 100);
            if (both(who, n, sig("pay()"), abi.encodeWithSignature("Customer_pay(uint256)", n), true)) treasury += n;
        } else {
            uint256 n = amount(word, 2, treasury);
            if (
                both(
                    who,
                    0,
                    abi.encodeWithSignature("spend(uint256)", n),
                    abi.encodeWithSignature("Owner_spend(uint256)", n),
                    true
                )
            ) treasury -= n;
        }
    }

    function sig(string memory s) private pure returns (bytes memory) {
        return abi.encodeWithSignature(s);
    }
}
