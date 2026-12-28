// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.26;

import "../Hunt.sol";

// The owner sets a reward, and the first with a solution gets it.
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
        uint256 n = pick(word, 2, 100);
        if (pick(word, 1, 2) == 0) {
            both(who, n, call("setReward()"), call("Anyone_setReward(uint256)", n), false);
        } else {
            n = n % 12;
            if (who == r && pick(word, 3, 2) == 0) {
                reenter(r, 0, call("claimReward(uint256)", 1), call("Anyone_claimReward(uint256)", 1), false);
                when("from inside");
            }
            both(who, 0, call("claimReward(uint256)", n), call("Anyone_claimReward(uint256)", n), false);
        }
    }

    function call(string memory f) private pure returns (bytes memory) {
        return abi.encodeWithSignature(f);
    }

    function call(string memory f, uint256 x) private pure returns (bytes memory) {
        return abi.encodeWithSignature(f, x);
    }
}
