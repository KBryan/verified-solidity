// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.26;

import {Base, Bytes48} from "./Reads.t.sol";

// Runs programs that read with EVM code of their own, on the hardfork that each
// test chooses. The constructor of an emitted contract creates one contract for
// each piece of code: the pieces.

interface IClz {
    function A_zeros(uint256) external returns (uint256);
    function A_echoes(Bytes48 calldata, bytes16) external returns (bytes32, bytes32);
}

interface IBlob {
    function A_blob(uint256) external returns (uint256);
}

/// Deploys a contract and, in the same transaction, calls its pieces.
contract Factory {
    function run(bytes memory code, bytes[] calldata attacks) external payable returns (address a) {
        assembly ("memory-safe") {
            a := create(callvalue(), add(code, 32), mload(code))
        }
        require(a != address(0), "not deployed");
        for (uint256 n = 1; n <= 2; n++) {
            address piece = pieceOf(a, n);
            for (uint256 i = 0; i < attacks.length; i++) {
                (bool ok,) = piece.call{gas: 100_000}(attacks[i]);
                ok;
            }
        }
    }

    /// The address of the nth contract that `a` created.
    function pieceOf(address a, uint256 n) public pure returns (address) {
        return address(uint160(uint256(keccak256(abi.encodePacked(hex"d694", a, uint8(n))))));
    }
}

contract CodeTest is Base {
    bytes constant CLZ = hex"6000351e60005260206000f3";
    bytes constant ECHO = hex"366000600037366000f3";
    Factory factory = new Factory();

    receive() external payable {}

    function clzCode() internal returns (bytes memory) {
        return bytes.concat(vm.getCode("clz.main.sol:ReachContract"), abi.encode(uint256(0)));
    }

    function blobCode() internal returns (bytes memory) {
        return bytes.concat(vm.getCode("blobhash.main.sol:ReachContract"), abi.encode(uint256(0)));
    }

    function clz() internal returns (IClz) {
        vm.setEvmVersion("osaka");
        return IClz(this.create{value: 1000}(clzCode(), 1000));
    }

    function plainLoop(uint256 x) internal pure returns (uint256 n) {
        for (n = 0; n < 256 && x >> (255 - n) == 0; n++) {}
    }

    function testClzAgreesWithAPlainLoop() public {
        IClz c = clz();
        require(c.A_zeros(0) == 256 && c.A_zeros(type(uint256).max) == 0, "the ends");
        for (uint256 i = 0; i < 1000; i++) {
            // Random, and of each length
            uint256 x = uint256(keccak256(abi.encode("clz", i))) >> (i % 256);
            require(c.A_zeros(x) == plainLoop(x), "differs");
        }
    }

    /// An opcode that is not there uses all the gas. This is enough for a
    /// deployment that works.
    function deploysCapped(bytes memory code, uint256 value) internal returns (bool ok) {
        (ok,) = address(this).call{gas: 10_000_000}(abi.encodeCall(this.create, (code, value)));
    }

    function testDeploysOnlyWhereTheOpcodeIs() public {
        bytes memory c = clzCode();
        bytes memory b = blobCode();
        string[5] memory forks = ["paris", "shanghai", "cancun", "prague", "osaka"];
        for (uint256 i = 0; i < 5; i++) {
            vm.setEvmVersion(forks[i]);
            require(deploysCapped(c, 1000) == (i == 4), string.concat("CLZ on ", forks[i]));
            require(deploysCapped(b, 0) == (i >= 2), string.concat("BLOBHASH on ", forks[i]));
        }
    }

    function testBlobhashIsThatOfTheTransaction() public {
        vm.setEvmVersion("cancun");
        IBlob b = IBlob(this.create(blobCode(), 0));
        bytes32[] memory hashes = new bytes32[](2);
        (hashes[0], hashes[1]) = (bytes32(uint256(1) << 248 | 5), bytes32(uint256(1) << 248 | 6));
        vm.blobhashes(hashes);
        for (uint256 i = 0; i < 2; i++) {
            require(b.A_blob(i) == uint256(hashes[i]), "another hash");
        }
        require(b.A_blob(2) == 0, "a blob that is not there");
    }

    function testFuzzTheBytesArriveAsTheyWereSent(Bytes48 calldata x, bytes16 y) public {
        (bytes32 a, bytes32 b) = clz().A_echoes(x, y);
        require(a == x.a && b == bytes32(bytes.concat(x.b, y)), "the bytes differ");
    }

    function checkPieces(address c) internal view {
        bytes32 one = keccak256(factory.pieceOf(c, 1).code);
        bytes32 two = keccak256(factory.pieceOf(c, 2).code);
        require(
            one == keccak256(CLZ) && two == keccak256(ECHO) || one == keccak256(ECHO) && two == keccak256(CLZ),
            "the pieces do not have the code of the program"
        );
        require(factory.pieceOf(c, 3).code.length == 0, "a third piece");
    }

    /// Nobody changes a piece: not later, and not in the transaction that
    /// deploys it, when SELFDESTRUCT would still remove code.
    function testFuzzStrangersCannotChangeThePieces(bytes[] calldata attacks, uint256 x, uint64 wei_) public {
        vm.setEvmVersion("osaka");
        address c = factory.run{value: 1000}(clzCode(), attacks);
        checkPieces(c);
        for (uint256 n = 1; n <= 2; n++) {
            address piece = factory.pieceOf(c, n);
            for (uint256 i = 0; i < attacks.length; i++) {
                (bool ok,) = piece.call{value: wei_, gas: 100_000}(attacks[i]);
                ok;
            }
        }
        checkPieces(c);
        require(IClz(c).A_zeros(x) == plainLoop(x), "the answer changed");
        require(c.balance == 1000, "the balance changed");
    }

    /// With any amount of gas, the deployment fails or everything works.
    function testNoAmountOfGasDeploysABrokenContract() public {
        vm.setEvmVersion("osaka");
        bytes memory data = abi.encodeCall(this.create, (clzCode(), 1000));
        uint256 worked;
        uint256 failed;
        for (uint256 g = 100_000; g < 3_000_000; g += 9_973) {
            (bool ok, bytes memory out) = address(this).call{gas: g}(data);
            if (ok) {
                address c = abi.decode(out, (address));
                checkPieces(c);
                require(IClz(c).A_zeros(1) == 255, "broken");
                worked++;
            } else {
                failed++;
            }
        }
        require(worked > 20 && failed > 20, "the sweep missed one side");
    }

    /// A program that brings no code creates no contract.
    function testNoPiecesWithoutCode() public {
        vm.setEvmVersion("osaka");
        vm.etch(address(0xc0de), hex"366000600037366000f3");
        address c = this.create{value: 1000}(
            bytes.concat(vm.getCode("reads.main.sol:ReachContract"), abi.encode(uint256(0))), 1000
        );
        require(factory.pieceOf(c, 1).code.length == 0, "a piece");
    }
}
