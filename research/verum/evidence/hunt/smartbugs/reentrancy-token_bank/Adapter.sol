// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.26;

import "../Hunt.sol";

// Holders pay in more than 1 ether, and the owner pays them out.
contract Adapter is Hunt {
    // Deploys the targets: Anvil's first account.
    address constant host = 0xf39Fd6e51aad88F6F4ce6aB8827279cffFb92266;
    // Has code, and may call again when it is paid.
    address r;

    address owner = host;
    address next = host;

    function attach() internal override {
        actor(host, true);
        actor(address(0xA11CE), false);
        actor(address(0xB0B), false);
        r = reenterer(false);
        deployModel(host, 0, abi.encode(0));
    }

    function act(uint256 word) internal override {
        address who = actors[pick(word, 0, 4)];
        address other = actors[pick(word, 1, 4)];
        uint256 k = pick(word, 2, 6);
        if (k < 2) {
            uint256 v = 1 ether + pick(word, 3, 20);
            if (v == 1 ether + 19) v = 1 ether - 1;
            both(who, v, k == 0 ? plain(word) : call("Deposit()"), call("Holder_deposit(uint256)", v), false);
        } else if (k == 2) {
            if (who != owner) when("not the owner");
            if (both(who, 0, call("changeOwner(address)", other), call("Admin_changeOwner(address)", other), false)) next = other;
        } else if (k == 3) {
            if (who != next) when("not the next owner");
            if (both(who, 0, call("confirmOwner()"), call("Admin_confirmOwner()"), false)) owner = next;
        } else {
            uint256 has = read(call("Holders(address)", other));
            uint256 n = amount(word, 3, has);
            uint256 again = amount(word, 5, has);
            if (who != owner) {
                when("not the owner");
            } else if (has == 0) {
                when("somebody who has nothing");
            } else if (other == r && owner == r && n <= has && again <= has) {
                reenter(r, 0, pay(r, again, true), pay(r, again, false), false);
                when("from inside");
            }
            both(who, 0, pay(other, n, true), pay(other, n, false), false);
        }
    }

    function pay(address to, uint256 n, bool onTarget_) private pure returns (bytes memory) {
        return call(onTarget_ ? "WithdrawToHolder(address,uint256)" : "Admin_withdrawToHolder(address,uint256)", to, n);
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

    function call(string memory f, address x, uint256 y) private pure returns (bytes memory) {
        return abi.encodeWithSignature(f, x, y);
    }

    function read(bytes memory question) private view returns (uint256) {
        (bool ok, bytes memory answer) = target.staticcall(question);
        require(ok, "a view fails");
        return abi.decode(answer, (uint256));
    }
}
