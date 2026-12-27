// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.26;

import "../Hunt.sol";

// A token. Its deployer has all 1000 at the start.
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
        deployModel(host, 0, abi.encode(0, 1000));
    }

    function act(uint256 word) internal override {
        address who = actors[pick(word, 0, 4)];
        address from = actors[pick(word, 1, 4)];
        uint256 t = pick(word, 2, 9);
        address to = t == 8 ? address(0) : actors[t % 4];
        if (to == address(0)) when("to the address zero");
        uint256 k = pick(word, 3, 3);
        uint256 n = amount(word, 4, read(call("balanceOf(address)", k == 2 ? from : who)));
        if (k == 0) both(who, 0, call("transfer(address,uint256)", to, n), call("Holder_transferTo(address,uint256)", to, n), true);
        if (k == 1) both(who, 0, call("approve(address,uint256)", to, n), call("Holder_approve(address,uint256)", to, n), true);
        if (k == 2) {
            both(
                who,
                0,
                abi.encodeWithSignature("transferFrom(address,address,uint256)", from, to, n),
                abi.encodeWithSignature("Holder_transferFrom(address,address,uint256)", from, to, n),
                true
            );
        }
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
