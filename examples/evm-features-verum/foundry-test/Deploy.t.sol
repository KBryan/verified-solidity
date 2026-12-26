// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.26;

import {Base} from "./Reads.t.sol";

interface IBlockHash {
    function Anyone_hashOf(uint256) external returns (uint256);
}

interface IDeploy {
    function A_all() external returns (uint256);
}

/// Gives back a word, and otherwise 128 bytes.
contract Echo {
    fallback(bytes calldata input) external returns (bytes memory) {
        return input.length == 32 ? input : new bytes(128);
    }
}

/// Examples that use the block in which the contract is deployed. For
/// EIP-2935 they run with the code that it puts on the chain, and the call that
/// each block makes to it.
contract DeployTest is Base {
    address constant HISTORY = 0x0000F90827F1C53a10cb7A02335B175320002935;
    address constant SYSTEM = 0xffffFFFfFFffffffffffffffFfFFFfffFFFfFFfE;
    bytes constant CODE =
        hex"3373fffffffffffffffffffffffffffffffffffffffe14604657602036036042575f35600143038111604257611fff81430311604257611fff9006545f5260205ff35b5f5ffd5b5f35611fff60014303065500";
    uint256 constant NUMBER = 20_000_000;

    function setUp() public {
        vm.setEvmVersion("prague");
        vm.warp(1798156799);
    }

    function code_(string memory name) internal returns (bytes memory) {
        return bytes.concat(vm.getCode(string.concat(name, ".main.sol:ReachContract")), abi.encode(uint256(0)));
    }

    /// `deploys`, with a limit: where an opcode is missing, all gas is used.
    function deploysNow(string memory name) internal returns (bool ok) {
        (ok,) = address(this).call{gas: 10_000_000}(abi.encodeCall(this.create, (code_(name), 0)));
    }

    /// A block, before the system call. If the code is there, Foundry itself
    /// stores hashes in it here, so a test that needs others adds the code later.
    function startBlock(uint256 number, bytes32 parent) internal {
        vm.roll(number);
        vm.setBlockhash(number - 1, parent);
    }

    function store(bytes32 parent) internal {
        vm.prank(SYSTEM);
        (bool ok,) = HISTORY.call(abi.encode(parent));
        require(ok, "the system call failed");
    }

    function testDeploysInAnyBlock() public {
        vm.etch(HISTORY, CODE);
        startBlock(NUMBER, "a");
        store("a");
        IBlockHash b = IBlockHash(this.create(code_("block-hash"), 0));
        require(b.Anyone_hashOf(NUMBER - 1) == uint256(bytes32("a")), "a");
        uint256 later = NUMBER + 10_000_000;
        startBlock(later, "b");
        store("b");
        require(deploysNow("block-hash"), "later");
        require(b.Anyone_hashOf(later - 1) == uint256(bytes32("b")), "b");
        uint256[4] memory none = [0, later - 8192, later, type(uint256).max];
        for (uint256 i = 0; i < 4; i++) {
            (bool ok,) = address(b).call(abi.encodeCall(b.Anyone_hashOf, (none[i])));
            require(!ok, "a hash that the contract does not have");
        }
    }

    function testNotWithoutTheContract() public {
        startBlock(NUMBER, "a");
        require(!deploysNow("block-hash") && !deploysNow("number-only"), "no code");
    }

    /// The code is there, but the chain does not store hashes in it.
    function testNotWhereHashesAreNotStored() public {
        startBlock(NUMBER, "a");
        vm.etch(HISTORY, CODE);
        require(!deploysNow("block-hash"), "all answers are zero");
        require(deploysNow("number-only"), "the example without an answer notices it now; correct the documentation");
        store("another");
        require(!deploysNow("block-hash"), "another hash");
        store("a");
        require(deploysNow("block-hash"), "the right hash");
    }

    /// The first block with EIP-2935 stores only the hash of the one before it.
    function testNoZeroForABlockFromBefore() public {
        startBlock(NUMBER, "a");
        vm.etch(HISTORY, CODE);
        store("a");
        IBlockHash b = IBlockHash(this.create(code_("block-hash"), 0));
        IBlockHash plain = IBlockHash(this.create(code_("number-only"), 0));
        uint256[2] memory before = [NUMBER - 2, NUMBER - 8191];
        for (uint256 i = 0; i < 2; i++) {
            require(plain.Anyone_hashOf(before[i]) == 0, "the system contract refuses it now; correct the documentation");
            (bool ok,) = address(b).call(abi.encodeCall(b.Anyone_hashOf, (before[i])));
            require(!ok, "a hash of zero");
        }
    }

    /// If BLOCKHASH also gives zero, the example passes. No step gives a zero.
    function testNoZeroWhereBlockhashIsZero() public {
        startBlock(NUMBER, 0);
        vm.etch(HISTORY, CODE);
        IBlockHash b = IBlockHash(this.create(code_("block-hash"), 0));
        (bool ok,) = address(b).call(abi.encodeCall(b.Anyone_hashOf, (NUMBER - 1)));
        require(!ok, "a hash of zero");
    }

    function testNotInBlockZero() public {
        vm.etch(HISTORY, CODE);
        vm.roll(0);
        require(!deploysNow("block-hash") && !deploysNow("number-only"), "there is no block before it");
    }

    /// The bytes that the examples send, and that only the constructor uses the
    /// block of the deployment.
    function testWhatTheExamplesSend() public {
        address echo = address(0xc0de);
        address one = address(0xbeef);
        vm.etch(echo, type(Echo).runtimeCode);
        vm.etch(one, hex"600160005260206000f3"); // gives 1
        vm.roll(NUMBER);
        bytes memory text = "123456789012345678901234567890123456789012345678";
        // It counts every call that starts with these bytes: three from the
        // examples and three from the step, and one of each.
        vm.expectCall(echo, "", 6);
        vm.expectCall(one, "", 2);
        vm.expectCall(echo, abi.encode(uint256(1798156799)), 1);
        vm.expectCall(echo, abi.encode(NUMBER - 1), 1);
        vm.expectCall(echo, abi.encodePacked(text, uint256(1798156799), NUMBER - 1), 1);
        vm.expectCall(one, "block.timestamp", 1);
        vm.expectCall(echo, abi.encode(uint256(1)), 1);
        vm.expectCall(echo, abi.encode(uint256(2)), 1);
        vm.expectCall(echo, abi.encodePacked(text, uint256(3), uint256(4)), 1);
        vm.expectCall(one, "abcdefghijklmno", 1);
        IDeploy d = IDeploy(this.create(code_("deploy"), 0));
        vm.warp(1798156799 + 365 days);
        vm.roll(NUMBER + 1);
        require(d.A_all() == 1, "another answer");
    }
}
