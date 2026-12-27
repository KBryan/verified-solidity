// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.26;

import "../Hunt.sol";

// Everybody has a balance of what they paid in, if it was more than 1 ether.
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
        deployModel(host, 0, abi.encode(0, 1 ether + 1, 0));
    }

    function look() internal override {
        for (uint256 i = 0; i < actors.length; i++) same(call("balances(address)", actors[i]), call("Bank_balances(address)", actors[i]));
    }

    function act(uint256 word) internal override {
        address who = actors[pick(word, 0, 4)];
        uint256 k = pick(word, 1, 4);
        if (k < 2) {
            uint256 v = pick(word, 6, 4) == 0 ? 1 ether - 1 + pick(word, 2, 3) : 1 ether + pick(word, 2, 100);
            if (k == 0) both(who, v, plain(word), call("Holder_give(uint256)", v), false);
            if (k == 1) both(who, v, abi.encodeWithSignature("Deposit()"), call("Holder_deposit(uint256)", v), false);
            return;
        }
        (bool ok, bytes memory answer) = target.staticcall(call("balances(address)", who));
        require(ok, "a view fails");
        uint256 has = abi.decode(answer, (uint256));
        uint256 n = amount(word, 2, has);
        if (n > has) {
            when("more than they have");
        } else if (who == r && pick(word, 6, 2) == 0) {
            uint256 again = amount(word, 4, has);
            reenter(r, 0, call("CashOut(uint256)", again), call("Holder_collect(uint256)", again), false);
            when("from inside");
        }
        both(who, 0, call("CashOut(uint256)", n), call("Holder_collect(uint256)", n), false);
    }

    // Without data, or with that of a function that it does not have.
    function plain(uint256 word) private pure returns (bytes memory) {
        return pick(word, 7, 3) == 0 ? bytes(hex"99999999") : bytes("");
    }

    function call(string memory f, uint256 x) private pure returns (bytes memory) {
        return abi.encodeWithSignature(f, x);
    }

    function call(string memory f, address x) private pure returns (bytes memory) {
        return abi.encodeWithSignature(f, x);
    }
}
