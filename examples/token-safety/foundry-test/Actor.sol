// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.26;

import "./TestToken.sol";

/// The Foundry cheatcodes used, declared locally.
interface Vm {
    function getCode(string calldata) external returns (bytes memory);
    function deal(address, uint256) external;
    function roll(uint256) external;
}

/// Someone who uses a contract, and who tries to use it again whenever a token
/// calls them. The tests of verified-atomic-swap and verified-secured-loan use it.
contract Actor {
    address app;
    bytes[] again;
    uint256 public tried;
    uint256 public entered;

    receive() external payable {}

    function approve(TestToken t, address spender) external {
        t.approve(spender, type(uint256).max);
    }

    function deploy(bytes memory code) external returns (address a) {
        assembly {
            a := create(0, add(code, 32), mload(code))
        }
        require(a != address(0), "deploy");
    }

    function arm(address app_, bytes[] calldata again_) external {
        app = app_;
        again = again_;
    }

    function run(address a, uint256 value, bytes calldata data) external returns (bool ok) {
        (ok,) = a.call{value: value}(data);
    }

    function onToken(address, bool) external {
        if (app == address(0)) return;
        tried++;
        for (uint256 i = 0; i < again.length; i++) {
            (bool ok,) = app.call(again[i]);
            if (ok) entered++;
        }
    }
}
