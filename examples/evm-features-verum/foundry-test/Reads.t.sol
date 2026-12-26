// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.26;

// Runs the emitted contracts (copied into src/ by run.sh). They are compiled for
// paris, and run on the hardfork that each test chooses.
// No forge-std dependency: plain requires keep the scratch project offline.

/// The Foundry cheatcodes used, declared locally.
interface Vm {
    function setEvmVersion(string calldata) external;
    function getCode(string calldata) external returns (bytes memory);
    function etch(address, bytes calldata) external;
    function expectCall(address, bytes calldata, uint64 count) external;
    function blobhashes(bytes32[] calldata) external;
    function readLine(string calldata) external returns (string memory);
    function parseBytes(string calldata) external pure returns (bytes memory);
    function warp(uint256) external;
    function roll(uint256) external;
    function setBlockhash(uint256, bytes32) external;
    function prank(address) external;
    function signP256(uint256 key, bytes32 digest) external pure returns (bytes32 r, bytes32 s);
    function publicKeyP256(uint256 key) external pure returns (uint256 x, uint256 y);
}

interface IVault {
    function Anyone_deposit(uint256) external payable returns (uint256);
    function Anyone_withdraw(address payable, uint256, uint256, uint256) external returns (uint256);
    function Anyone_isValid(bytes32, uint256, uint256, uint256, uint256) external returns (bool);
    function Anyone_leadingZeros(uint256) external returns (uint256);
    function Anyone_blob(uint256) external returns (uint256);
}

struct Bytes48 {
    bytes32 a;
    bytes16 b;
}

struct Echoed {
    uint8 which;
    bool none;
    bytes32[4] some;
}

interface IReads {
    function A_read(uint256) external returns (uint256);
    function A_ignore(uint256) external returns (bool);
    function A_orNothing(uint256) external returns (bool, uint256);
    function A_above5(uint256) external returns (uint256);
    function A_agree(uint256) external returns (bool);
    function A_dig(uint256) external returns (bool);
    function A_echo(Bytes48 calldata, bytes16, bytes32[2] calldata) external returns (Echoed memory);
    function State_count() external view returns (uint256);
    function _reachCurrentState() external view returns (uint256, bytes memory);
}

/// What the tests put at the address that reads.verum reads. It calls the
/// contract back, and answers whether that worked.
contract CallsBack {
    fallback(bytes calldata) external returns (bytes memory) {
        (bool step,) = msg.sender.call(abi.encodeCall(IReads.A_read, (1)));
        (bool view_,) = msg.sender.staticcall(abi.encodeCall(IReads.State_count, ()));
        (bool state,) = msg.sender.staticcall(abi.encodeCall(IReads._reachCurrentState, ()));
        return abi.encode((step ? 1 : 0) + (view_ ? 2 : 0) + (state ? 4 : 0));
    }
}

abstract contract Base {
    Vm constant vm = Vm(address(uint160(uint256(keccak256("hevm cheat code")))));

    function create(bytes memory code, uint256 value) public payable returns (address a) {
        assembly ("memory-safe") {
            a := create(value, add(code, 32), mload(code))
        }
        require(a != address(0), "not deployed");
    }

    function deploys(bytes memory code, uint256 value) internal returns (bool ok) {
        (ok,) = address(this).call(abi.encodeCall(this.create, (code, value)));
    }
}

/// The program in index.verum, with the real precompile.
contract P256Test is Base {
    uint256 constant KEY = 0xA11CE;
    uint256 constant N = 0xffffffff00000000ffffffffffffffffbce6faada7179e84f3b9cac2fc632551;

    receive() external payable {}

    function vaultCode() internal returns (bytes memory) {
        (uint256 x, uint256 y) = vm.publicKeyP256(KEY);
        return bytes.concat(vm.getCode("index.main.sol:ReachContract"), abi.encode(uint256(0), x, y));
    }

    function vault() internal returns (IVault) {
        vm.setEvmVersion("osaka");
        return IVault(this.create(vaultCode(), 0));
    }

    /// The constructor refuses every chain without the precompile or an opcode.
    function testDeploysOnlyWhereThePrecompileIs() public {
        bytes memory code = vaultCode();
        string[4] memory without = ["paris", "shanghai", "cancun", "prague"];
        for (uint256 i = 0; i < 4; i++) {
            vm.setEvmVersion(without[i]);
            require(!deploys(code, 0), without[i]);
        }
        vm.setEvmVersion("osaka");
        require(deploys(code, 0), "osaka");
    }

    /// The test vectors of EIP-7951, without those that it has twice. A line is
    /// the input, and 01 if the signature is valid.
    function testTheVectorsOfTheEip() public {
        IVault v = vault();
        uint256 n;
        uint256 valid;
        while (true) {
            string memory text = vm.readLine("p256-vectors.txt");
            if (bytes(text).length == 0) break;
            bytes memory line = vm.parseBytes(string.concat("0x", text));
            require(line.length == 161, "not a vector");
            bool expected = line[160] == 0x01;
            assembly {
                mstore(line, 160)
            }
            (bytes32 h, uint256 r, uint256 s, uint256 x, uint256 y) =
                abi.decode(line, (bytes32, uint256, uint256, uint256, uint256));
            require(v.Anyone_isValid(h, r, s, x, y) == expected, "another answer than the EIP");
            n++;
            if (expected) valid++;
        }
        require(n == 294 && valid == 210, "vectors are missing");
    }

    /// The opcodes of the same program. Code.t.sol tests them further.
    function testTheOpcodes() public {
        IVault v = vault();
        // The test cases of EIP-7939
        require(v.Anyone_leadingZeros(0) == 256, "0");
        require(v.Anyone_leadingZeros(1 << 255) == 0, "the highest bit");
        require(v.Anyone_leadingZeros(type(uint256).max) == 0, "all bits");
        require(v.Anyone_leadingZeros(1 << 254) == 1, "the second bit");
        require(v.Anyone_leadingZeros(type(uint256).max >> 1) == 1, "all but one");
        require(v.Anyone_leadingZeros(1) == 255, "the lowest bit");
        bytes32[] memory hashes = new bytes32[](1);
        hashes[0] = bytes32(uint256(1) << 248 | 5);
        vm.blobhashes(hashes);
        require(v.Anyone_blob(0) == uint256(hashes[0]) && v.Anyone_blob(1) == 0, "another blob");
    }

    function testFuzzValidAndAltered(uint248 key, bytes32 h, uint8 which, uint256 change) public {
        if (key == 0 || change == 0) return;
        IVault v = vault();
        (uint256 x, uint256 y) = vm.publicKeyP256(key);
        (bytes32 r_, bytes32 s_) = vm.signP256(key, h);
        uint256[5] memory a = [uint256(h), uint256(r_), uint256(s_), x, y];
        require(v.Anyone_isValid(h, a[1], a[2], x, y), "a valid signature was refused");
        uint256 old = a[which % 5];
        unchecked {
            a[which % 5] = old + change;
        }
        // (r, n - s) is the other valid signature, and hashes count modulo n.
        if (which % 5 == 2 && a[2] == N - old) return;
        if (which % 5 == 0 && a[0] % N == old % N) return;
        require(!v.Anyone_isValid(bytes32(a[0]), a[1], a[2], a[3], a[4]), "an altered one was accepted");
    }

    function sign(IVault v, uint256 key, uint256 count, address to, uint256 amount) internal view returns (uint256, uint256) {
        bytes32 h = sha256(abi.encode(block.chainid, v, count, to, amount));
        (bytes32 r, bytes32 s) = vm.signP256(key, h);
        return (uint256(r), uint256(s));
    }

    function withdraws(IVault v, uint256 amount, uint256 r, uint256 s) internal returns (bool ok) {
        (ok,) = address(v).call(abi.encodeCall(v.Anyone_withdraw, (payable(this), amount, r, s)));
    }

    function testOnlyTheOwnersSignatureTakesMoney() public {
        IVault v = vault();
        v.Anyone_deposit{value: 100}(100);
        (uint256 r, uint256 s) = sign(v, KEY + 1, 0, address(this), 60);
        require(!withdraws(v, 60, r, s), "signed by another key");
        (r, s) = sign(v, KEY, 0, address(this), 60);
        require(!withdraws(v, 61, r, s), "another amount");
        require(address(v).balance == 100, "paid without a signature");
        uint256 before = address(this).balance;
        require(withdraws(v, 60, r, s), "the owner's signature was refused");
        require(address(this).balance == before + 60 && address(v).balance == 40, "not paid");
        require(!withdraws(v, 40, r, s) && !withdraws(v, 60, r, s), "used twice");
        require(!withdraws(v, 40, r, N - s), "the other signature was used");
    }

    /// With any amount of gas, a valid signature is accepted or everything
    /// reverts: a caller cannot make it look invalid.
    function testNoAmountOfGasMakesAValidSignatureInvalid() public {
        IVault v = vault();
        (uint256 x, uint256 y) = vm.publicKeyP256(KEY);
        (bytes32 r, bytes32 s) = vm.signP256(KEY, "gas");
        bytes memory data = abi.encodeCall(v.Anyone_isValid, ("gas", uint256(r), uint256(s), x, y));
        uint256 accepted;
        uint256 reverted;
        for (uint256 g = 5000; g < 80000; g += 37) {
            (bool ok, bytes memory out) = address(v).call{gas: g}(data);
            if (ok) {
                require(abi.decode(out, (bool)), "a valid signature looked invalid");
                accepted++;
            } else {
                reverted++;
            }
        }
        require(accepted > 100 && reverted > 100, "the sweep missed one side");
    }
}

/// The program in reads.verum, with code of the tests' choice at the address.
contract ReadsTest is Base {
    address constant TARGET = address(0xc0de);
    // Gives back its input.
    bytes constant ECHO = hex"366000600037366000f3";

    IReads c;

    function at(bytes memory code) internal {
        vm.etch(TARGET, code);
    }

    function setUp() public {
        at(ECHO);
        c = IReads(this.create{value: 1000}(code_(), 1000));
    }

    function code_() internal returns (bytes memory) {
        return bytes.concat(vm.getCode("reads.main.sol:ReachContract"), abi.encode(uint256(0)));
    }

    /// Some of the codes use all the gas they get, so there is a limit. It is
    /// more than enough for the most expensive one that gives an answer.
    function call_(bytes memory data) internal returns (bool ok) {
        (ok,) = address(c).call{gas: 5_000_000}(data);
    }

    function untouched() internal view {
        require(address(c).balance == 1000, "the balance changed");
        require(TARGET.balance == 0, "the target was paid");
    }

    function returnsSize(uint256 n) internal pure returns (bytes memory) {
        return bytes.concat(hex"63", bytes4(uint32(n)), hex"6000f3");
    }

    /// The bytes arrive as they were sent, for every type.
    function testFuzzTheAnswerIsWhatTheAddressGave(uint256 x, Bytes48 calldata a, bytes16 b, bytes32[2] calldata d)
        public
    {
        require(c.A_read(x) == x, "UInt");
        require(c.A_dig(x), "Digest");
        (bool some, uint256 v) = c.A_orNothing(x);
        require(some && v == x, "Maybe(UInt)");
        Echoed memory e = c.A_echo(a, b, d);
        require(e.which == 1, "Some");
        require(
            keccak256(abi.encode(e.some)) == keccak256(abi.encodePacked(a.a, a.b, b, d[0], d[1])), "the bytes differ"
        );
    }

    /// The constructor runs the example: no code, another answer, a failure or
    /// another size refuse the deployment.
    function testTheExampleIsRun() public {
        bytes memory code = code_();
        at("");
        require(!deploys(code, 1000), "no code");
        // Its input, of the right size, with another first byte
        at(hex"36600060003760ff600053366000f3");
        require(!deploys(code, 1000), "another answer");
        at(hex"fe");
        require(!deploys(code, 1000), "fails");
        at(returnsSize(33));
        require(!deploys(code, 1000), "size");
        at(ECHO);
        require(deploys(code, 1000), "echo");
    }

    /// One declaration used for two types has two examples to run.
    function testTheExampleIsRunForEachType() public {
        bytes32 example = "12345678901234567890123456789012";
        bytes32 published = "abcdefghijklmnopqrstuvwxyzabcdef";
        vm.expectCall(TARGET, abi.encode(example), 2);
        this.create(bytes.concat(vm.getCode("twice.main.sol:ReachContract"), abi.encode(uint256(0), published)), 0);
    }

    /// Whatever the code at the address tries, it changes nothing.
    function testItCannotChangeAnything() public {
        bytes[7] memory acts = [
            bytes(hex"600160005560206000f3"), // SSTORE
            hex"600160005d60206000f3", // TSTORE
            hex"60006000a060206000f3", // LOG0
            hex"600060006000f060206000f3", // CREATE
            hex"60006000600060006001335af160206000f3", // CALL with 1 wei
            hex"33ff", // SELFDESTRUCT
            hex"60006000fd" // REVERT
        ];
        string[2] memory forks = ["paris", "osaka"];
        for (uint256 f = 0; f < 2; f++) {
            vm.setEvmVersion(forks[f]);
            for (uint256 i = 0; i < acts.length; i++) {
                at(acts[i]);
                // An ordinary call to it works, so it is the read that stops it.
                (bool ok,) = TARGET.call{gas: 1_000_000}("");
                bool works = i != 6 && !(i == 1 && f == 0); // paris has no TSTORE
                require(ok == works, "not the code that was meant");
                at(acts[i]);
                require(!call_(abi.encodeCall(c.A_read, (9))), "A_read went on");
                require(!call_(abi.encodeCall(c.A_ignore, (9))), "A_ignore went on");
                require(!call_(abi.encodeCall(c.A_orNothing, (9))), "A_orNothing went on");
                require(TARGET.code.length == acts[i].length, "the target is gone");
            }
        }
        untouched();
        at(ECHO);
        require(c.A_read(5) == 5, "the contract is stuck");
    }

    /// It cannot run a step, or see the views in the middle of one.
    function testItCannotCallBack() public {
        at(address(new CallsBack()).code);
        require(c.A_read(1) == 0, "it called back");
        require(c.State_count() == 7, "the view is locked afterwards");
        untouched();
    }

    /// The contract takes no ETH, also after a read.
    function testReceiveStaysClosed() public {
        (bool ok,) = address(c).call{value: 1}("");
        require(!ok, "took ETH");
        c.A_read(1);
        (ok,) = address(c).call{value: 1}("");
        require(!ok, "took ETH after a read");
        untouched();
    }

    /// Only the exact size is an answer, and only a `Maybe` may have none.
    function testSizes() public {
        uint256[7] memory sizes = [uint256(1), 31, 33, 64, 128, 1024, 1 << 20];
        for (uint256 i = 0; i < sizes.length; i++) {
            at(returnsSize(sizes[i]));
            require(!call_(abi.encodeCall(c.A_read, (9))), "A_read went on");
            require(!call_(abi.encodeCall(c.A_ignore, (9))), "A_ignore went on");
            require(!call_(abi.encodeCall(c.A_orNothing, (9))), "A_orNothing went on");
        }
        bytes[2] memory empty = [bytes(""), hex"00"];
        for (uint256 i = 0; i < 2; i++) {
            at(empty[i]);
            require(!call_(abi.encodeCall(c.A_read, (9))), "nothing was an answer");
            (bool some, uint256 v) = c.A_orNothing(9);
            require(!some && v == 0, "not None");
            Bytes48 memory a;
            bytes32[2] memory d;
            require(c.A_echo(a, 0, d).which == 0, "not None");
        }
        untouched();
    }

    /// A large answer costs the target gas, and is not copied.
    function testALargeAnswerIsNotCopied() public {
        at(returnsSize(1 << 20));
        uint256 g = gasleft();
        address(c).call(abi.encodeCall(c.A_read, (9)));
        // Making 1 MB costs the target 2.2 million; copying it, as much again.
        require(g - gasleft() < 3_000_000, "copied");
    }

    /// A read in a branch that is not taken is not made.
    function testABranchNotTakenDoesNotRead() public {
        at(hex"fe");
        require(c.A_above5(5) == 0, "5");
        require(!call_(abi.encodeCall(c.A_above5, (6))), "6 was not read");
    }

    /// Two equal reads are two calls: this target answers with the gas left.
    function testTwoReadsAreTwoCalls() public {
        at(hex"5a60005260206000f3");
        require(!c.A_agree(1), "one call was used twice");
        at(ECHO);
        require(c.A_agree(1), "echo");
    }

    /// The same, for a target that needs so much gas that the 1/64 which is kept
    /// from it would be enough to finish the step without an answer.
    function testNoAmountOfGasGivesNothing() public {
        // Writes to memory up to 1 MB, then answers 1.
        at(hex"6001620fffe052600160005260206000f3");
        bytes memory data = abi.encodeCall(c.A_orNothing, (9));
        uint256 ok_;
        uint256 no_;
        for (uint256 g = 1_000_000; g < 4_000_000; g += 9_973) {
            (bool ok, bytes memory out) = address(c).call{gas: g}(data);
            if (ok) {
                (bool some, uint256 v) = abi.decode(out, (bool, uint256));
                require(some && v == 1, "too little gas looked like nothing");
                ok_++;
            } else {
                no_++;
            }
        }
        require(ok_ > 50 && no_ > 50, "the sweep missed one side");
    }
}
