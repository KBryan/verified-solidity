// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.26;

import {Base} from "./Reads.t.sol";

interface IBeacon {
    function Anyone_rootAt(uint256) external returns (uint256);
}

/// The program in beacon-root.verum, with the code that EIP-4788 puts on the
/// chain, and the call that each block makes to it.
contract BeaconTest is Base {
    address constant ROOTS = 0x000F3df6D732807Ef1319fB7B8bB8522d0Beac02;
    address constant SYSTEM = 0xffffFFFfFFffffffffffffffFfFFFfffFFFfFFfE;
    bytes constant CODE =
        hex"3373fffffffffffffffffffffffffffffffffffffffe14604d57602036146024575f5ffd5b5f35801560495762001fff810690815414603c575f5ffd5b62001fff01545f5260205ff35b5f5ffd5b62001fff42064281555f359062001fff015500";
    // As in the program
    uint256 constant EXAMPLE = 1798156799;
    uint256 constant SLOT = 12;

    function setUp() public {
        vm.setEvmVersion("cancun");
        vm.etch(ROOTS, CODE);
    }

    function code_() internal returns (bytes memory) {
        return bytes.concat(vm.getCode("beacon-root.main.sol:ReachContract"), abi.encode(uint256(0)));
    }

    function startBlock(uint256 time, bytes32 root) internal {
        vm.warp(time);
        vm.prank(SYSTEM);
        (bool ok,) = ROOTS.call(abi.encode(root));
        require(ok, "the system call failed");
    }

    /// `deploys`, with a limit: where an opcode is missing, all gas is used.
    function deploysNow() internal returns (bool ok) {
        (ok,) = address(this).call{gas: 10_000_000}(abi.encodeCall(this.create, (code_(), 0)));
    }

    function testGivesTheRootOrStops() public {
        startBlock(EXAMPLE, "a");
        IBeacon b = IBeacon(this.create(code_(), 0));
        startBlock(EXAMPLE + SLOT, "b");
        require(b.Anyone_rootAt(EXAMPLE) == uint256(bytes32("a")), "a");
        require(b.Anyone_rootAt(EXAMPLE + SLOT) == uint256(bytes32("b")), "b");
        uint256[4] memory none = [0, EXAMPLE + 1, EXAMPLE + 2 * SLOT, type(uint256).max];
        for (uint256 i = 0; i < 4; i++) {
            (bool ok,) = address(b).call(abi.encodeCall(b.Anyone_rootAt, (none[i])));
            require(!ok, "a root for a time without a block");
        }
    }

    function testDeploysOnlyWhereTheContractIs() public {
        require(!deploysNow(), "before the block of the example");
        startBlock(EXAMPLE, "a");
        string[3] memory with = ["cancun", "prague", "osaka"];
        for (uint256 i = 0; i < 3; i++) {
            vm.setEvmVersion(with[i]);
            require(deploysNow(), with[i]);
        }
        vm.etch(ROOTS, "");
        string[2] memory without = ["paris", "shanghai"];
        for (uint256 i = 0; i < 2; i++) {
            vm.setEvmVersion(without[i]);
            require(!deploysNow(), without[i]);
        }
    }

    /// What the program warns of: the example is forgotten after 8191 slots.
    /// A contract from before that goes on working.
    function testTheExampleIsForgotten() public {
        startBlock(EXAMPLE, "a");
        IBeacon b = IBeacon(this.create(code_(), 0));
        startBlock(EXAMPLE + 8190 * SLOT, "last");
        require(deploysNow(), "still known");
        startBlock(EXAMPLE + 8191 * SLOT, "next");
        require(!deploysNow(), "forgotten");
        require(b.Anyone_rootAt(EXAMPLE + 8191 * SLOT) == uint256(bytes32("next")), "the old one stopped");
    }
}
