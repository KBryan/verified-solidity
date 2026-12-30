// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.26;

// Runs the Reach-emitted contract (copied into src/ by run.sh) to check what
// `sha256`, `keccak256`, `Bytes.fromUInt` and `Contract.rawCall` do on chain.
// No forge-std dependency: plain requires keep the scratch project offline.
import {ReachContract} from "../src/index.main.sol";

/// The emitted contract's API, declared here so the test does not depend on the
/// names solc output gives its generated structs. Selectors depend only on the ABI types.
interface IReach {
    struct Pair {
        bytes32 a;
        bytes32 b;
    }

    struct Result {
        bool ok;
        bytes data;
    }

    function hashDyn(bytes calldata b) external payable returns (bytes32);
    function hash4(bytes4 b) external payable returns (bytes32);
    function hash64(Pair calldata b) external payable returns (bytes32);
    function keccakDyn(bytes calldata b) external payable returns (bytes32);
    function keccak64(Pair calldata b) external payable returns (bytes32);
    function eip712(bytes32 domain, bytes32 structHash) external payable returns (bytes32);
    function hashMany(bytes calldata a, bytes4 b, Pair calldata c) external payable returns (bytes32);
    function u32(uint256 x) external payable returns (bytes4);
    function u256(uint256 x) external payable returns (bytes32);
    function lmsLeaf(bytes16 I, uint256 r, bytes32 K) external payable returns (bytes32);
    function toUInt4(bytes4 b) external payable returns (uint256);
    function toUInt32(bytes32 b) external payable returns (uint256);
    function fromAddr(address a) external payable returns (bytes32);
    function dynLen(bytes calldata d) external payable returns (uint256);
    function selector(bytes calldata d) external payable returns (bytes4);
    function sliceAt(bytes calldata d, uint256 start) external payable returns (bytes2);
    function hashArr(bytes32[3] calldata zs) external payable returns (bytes32);
    function countBelow(uint256 x) external payable returns (uint256);
    function viewSecs() external view returns (uint256);
    function call(address payable target, bytes calldata data, uint256 gas, uint256 value)
        external
        payable
        returns (Result memory);
    function send(address payable to, uint256 value) external payable returns (bool);
}

/// The Foundry cheatcodes used, declared locally.
interface Vm {
    function cool(address) external;
    function etch(address, bytes calldata) external;
    function warp(uint256) external;
}

contract Target {
    // Not 0 at first: Amsterdam charges more for a new slot than these tests give.
    uint256 public gasAtEntry = 1;

    function echo(uint256 x) external payable returns (uint256) {
        return x;
    }

    function fail() external payable {
        revert("nope");
    }

    function measure() external {
        gasAtEntry = gasleft();
    }

    function measurePay() external payable {
        gasAtEntry = gasleft();
    }

    /// The gas it was given, without using storage.
    function gasGiven() external payable returns (uint256) {
        return gasleft();
    }

    function burn() external pure {
        while (true) {}
    }
}

/// Just enough of a token for the contract to track.
contract Token {
    mapping(address => mapping(address => uint256)) public allowance;
    mapping(address => uint256) public balanceOf;

    function approve(address spender, uint256 amount) external returns (bool) {
        allowance[msg.sender][spender] = amount;
        return true;
    }
}

/// Calls back into the Reach contract while its raw call is in progress.
contract Reenter {
    IReach immutable c;

    constructor(IReach c_) {
        c = c_;
    }

    function go() external {
        c.hashDyn("x");
    }
}

contract DeployTest {
    Vm constant vm = Vm(address(uint160(uint256(keccak256("hevm cheat code")))));
    IReach c;
    Target t;
    Token tok;

    receive() external payable {}

    function setUp() public {
        // The constructor takes the first publication: (time check 0, token).
        tok = new Token();
        bytes memory init =
            abi.encodePacked(type(ReachContract).creationCode, abi.encode(uint256(0), address(tok)));
        address a;
        assembly {
            a := create(0, add(init, 0x20), mload(init))
        }
        require(a != address(0), "deploy failed");
        c = IReach(a);
        t = new Target();
    }

    // ───────────── sha256 ─────────────

    function test_sha256_known_vectors() public {
        // FIPS 180-2 "abc", and the empty string.
        require(
            c.hashDyn("abc") == hex"ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad",
            "sha256(abc)"
        );
        require(
            c.hashDyn("") == hex"e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855",
            "sha256(empty)"
        );
        require(c.hash4(bytes4("abcd")) == sha256("abcd"), "sha256(Bytes(4))");
    }

    function test_sha256_multi_chunk_bytes() public {
        // Bytes(64) is two 32-byte chunks in Solidity: the hash covers all 64 bytes, in order.
        bytes32 a = keccak256("a");
        bytes32 b = keccak256("b");
        require(c.hash64(IReach.Pair(a, b)) == sha256(abi.encodePacked(a, b)), "sha256(Bytes(64))");
        require(c.hash64(IReach.Pair(b, a)) != c.hash64(IReach.Pair(a, b)), "chunk order matters");
    }

    // ───────────── keccak256 ─────────────

    function test_keccak256_known_vectors() public {
        // Ethereum's Keccak-256, not NIST SHA3-256 (which gives 3a985da7... for "abc").
        require(
            c.keccakDyn("abc") == hex"4e03657aea45a94fc7d47ba826c8d667c0d1e6e33a64a036ec44f58fa12d6c45",
            "keccak256(abc)"
        );
        require(
            c.keccakDyn("") == hex"c5d2460186f7233c927e7db2dcc703c0e500b653ca82273b7bfad8045d85a470",
            "keccak256(empty)"
        );
        // An EIP-712 style preimage: raw bytes, with no ABI encoding added.
        bytes memory m = abi.encodePacked(hex"1901", bytes32(uint256(1)), bytes32(uint256(2)));
        require(c.keccakDyn(m) == keccak256(m), "keccak256(EIP-712 preimage)");
    }

    function test_keccak256_multi_chunk_bytes() public {
        bytes32 a = keccak256("a");
        bytes32 b = keccak256("b");
        require(c.keccak64(IReach.Pair(a, b)) == keccak256(abi.encodePacked(a, b)), "keccak256(Bytes(64))");
        require(c.keccak64(IReach.Pair(a, b)) != c.hash64(IReach.Pair(a, b)), "differs from sha256");
    }

    function test_keccak256_eip712_digest() public {
        // keccak256(Bytes.fromHex('0x1901'), domain, structHash): no ABI encoding is added.
        bytes32 d = keccak256("domain");
        bytes32 s = keccak256("struct");
        require(c.eip712(d, s) == keccak256(abi.encodePacked(hex"1901", d, s)), "EIP-712 digest");
    }

    function test_sha256_of_several_arguments() public {
        bytes32 x = sha256("x");
        bytes32 y = sha256("y");
        require(
            c.hashMany("hello", bytes4("abcd"), IReach.Pair(x, y))
                == sha256(abi.encodePacked("hello", bytes4("abcd"), x, y)),
            "sha256(BytesDyn, Bytes(4), Bytes(64))"
        );
        require(
            c.hashMany("", bytes4("abcd"), IReach.Pair(x, y)) == sha256(abi.encodePacked(bytes4("abcd"), x, y)),
            "empty BytesDyn adds nothing"
        );
    }

    // ───────────── Bytes.fromUInt ─────────────

    function test_fromUInt_is_big_endian() public {
        require(c.u32(0) == bytes4(0), "0");
        require(c.u32(1) == hex"00000001", "1");
        require(c.u32(0x01020304) == hex"01020304", "byte order");
        require(c.u32(type(uint32).max) == hex"ffffffff", "largest that fits");
        require(c.u256(1) == bytes32(uint256(1)), "u256(1)");
        require(c.u256(type(uint256).max) == bytes32(type(uint256).max), "u256(max)");
    }

    function test_fromUInt_rejects_what_does_not_fit() public {
        // The API's check rejects it; the verifier proved nothing gets past that.
        (bool ok,) = address(c).call(abi.encodeCall(IReach.u32, (uint256(1) << 32)));
        require(!ok, "2^32 does not fit in 4 bytes");
    }

    function test_fromUInt_lms_leaf_hash() public {
        bytes16 I = bytes16(keccak256("I"));
        bytes32 K = keccak256("K");
        uint32 r = 0x00010203;
        require(
            c.lmsLeaf(I, r, K) == sha256(abi.encodePacked(I, r, uint16(0x8282), K)),
            "H(I || u32str(r) || u16str(D_LEAF) || K)"
        );
    }

    // ───────────── Bytes.toUInt, Bytes.fromAddress ─────────────

    function test_toUInt_is_big_endian() public {
        require(c.toUInt4(hex"01020304") == 0x01020304, "Bytes(4)");
        require(c.toUInt4(hex"ffffffff") == type(uint32).max, "Bytes(4) max");
        bytes32 h = keccak256("x");
        require(c.toUInt32(h) == uint256(h), "Bytes(32)");
    }

    function test_fromAddress_matches_abi_encode() public {
        address a = address(0x1234567890AbcdEF1234567890aBcdef12345678);
        require(c.fromAddr(a) == bytes32(abi.encode(a)), "abi.encode(address)");
    }

    // ───────────── BytesDyn.length, BytesDyn.slice ─────────────

    function test_bytesDyn_length_and_selector() public {
        bytes memory d = abi.encodeWithSelector(bytes4(0xa9059cbb), address(1), uint256(2));
        require(c.dynLen(d) == d.length, "length");
        require(c.dynLen("") == 0, "empty");
        require(c.selector(d) == bytes4(0xa9059cbb), "selector");
        (bool ok,) = address(c).call(abi.encodeCall(IReach.selector, (hex"a9059c")));
        require(!ok, "3 bytes have no selector");
    }

    function test_bytesDyn_slice_bounds() public {
        bytes memory d = hex"00112233445566";
        require(c.sliceAt(d, 0) == hex"0011", "start");
        require(c.sliceAt(d, 3) == hex"3344", "middle");
        require(c.sliceAt(d, 5) == hex"5566", "last two bytes");
        (bool ok,) = address(c).call(abi.encodeCall(IReach.sliceAt, (d, 6)));
        require(!ok, "one byte past the end");
    }

    // ───────────── hashing arrays, Array.range, thisViewSecs ─────────────

    function test_sha256_of_array() public {
        bytes32[3] memory zs = [keccak256("a"), keccak256("b"), keccak256("c")];
        require(c.hashArr(zs) == sha256(abi.encodePacked(hex"8080", zs[0], zs[1], zs[2])), "array is its elements");
    }

    function test_array_range_loop() public {
        require(c.countBelow(0) == 0, "0");
        require(c.countBelow(7) == 7, "7");
        require(c.countBelow(40) == 40, "40");
        require(c.countBelow(1000) == 40, "capped at the range");
    }

    function test_thisViewSecs_is_the_current_block_time() public {
        vm.warp(1_700_000_000);
        require(c.viewSecs() == 1_700_000_000, "first");
        vm.warp(1_800_000_000);
        require(c.viewSecs() == 1_800_000_000, "moves with the block");
    }

    // ───────────── rawCall ─────────────

    function test_rawCall_success_returns_data_and_forwards_value() public {
        IReach.Result memory r = c.call{value: 1 ether}(
            payable(address(t)), abi.encodeCall(Target.echo, (7)), 100_000, 1 ether
        );
        require(r.ok, "call should succeed");
        require(abi.decode(r.data, (uint256)) == 7, "return data");
        require(address(t).balance == 1 ether, "value forwarded");
        require(address(c).balance == 0, "contract keeps nothing");
    }

    function test_rawCall_failure_does_not_revert_and_refunds() public {
        uint256 before = address(this).balance;
        IReach.Result memory r = c.call{value: 1 ether}(
            payable(address(t)), abi.encodeCall(Target.fail, ()), 100_000, 1 ether
        );
        require(!r.ok, "call should fail");
        require(
            keccak256(r.data) == keccak256(abi.encodeWithSignature("Error(string)", "nope")),
            "revert data is returned"
        );
        require(address(this).balance == before, "payment refunded to caller");
        require(address(t).balance == 0, "target got nothing");
        require(address(c).balance == 0, "contract keeps nothing");
    }

    function test_rawCall_forwards_exact_gas() public {
        uint256 g = 50_000;
        IReach.Result memory r = c.call(payable(address(t)), abi.encodeCall(Target.measure, ()), g, 0);
        require(r.ok, "measure should succeed");
        // gasleft() in the callee is g less its own dispatch: a few hundred gas at most.
        require(t.gasAtEntry() <= g && t.gasAtEntry() > g - 500, "callee received all of g");
    }

    function test_rawCall_reverts_when_gas_cannot_be_forwarded() public {
        bytes memory payload = abi.encodeCall(
            IReach.call, (payable(address(t)), abi.encodeCall(Target.measure, ()), 1_000_000, 0)
        );
        (bool ok,) = address(c).call{gas: 300_000}(payload);
        require(!ok, "must revert rather than forward less than the requested gas");
        (ok,) = address(c).call{gas: 2_000_000}(payload);
        require(ok, "succeeds once enough gas is supplied");
    }

    /// At every outer gas limit, `call` either reverts or forwards all of g. Binary-search
    /// the least limit that succeeds, in the costliest case: cold target, value attached.
    function test_rawCall_never_forwards_less_than_requested_gas() public {
        uint256 g = 50_000;
        bytes memory payload = abi.encodeCall(
            IReach.call, (payable(address(t)), abi.encodeCall(Target.measurePay, ()), g, 1 wei)
        );
        uint256 lo = g; // fails
        uint256 hi = 1_000_000; // succeeds
        while (lo + 1 < hi) {
            uint256 mid = (lo + hi) / 2;
            if (_callAtGas(payload, mid, g)) hi = mid;
            else lo = mid;
        }
        require(_callAtGas(payload, hi, g), "succeeds at the boundary");
    }

    function _callAtGas(bytes memory payload, uint256 gasLimit, uint256 g) internal returns (bool) {
        vm.cool(address(t));
        vm.cool(address(c));
        (bool ok, bytes memory ret) = address(c).call{value: 1 wei, gas: gasLimit}(payload);
        if (!ok) return false;
        IReach.Result memory r = abi.decode(ret, (IReach.Result));
        require(r.ok, "outer call succeeded but the inner call failed");
        require(t.gasAtEntry() > g - 500, "outer call succeeded but forwarded less than g");
        return true;
    }

    /// The same where the CALL itself costs the most: the target is cold and is an
    /// account that delegates to cold code (EIP-7702), and there is a payment. The
    /// target must get, at the least gas limit that `call` accepts, exactly what it
    /// gets when there is plenty. run.sh runs this at the prices of several forks.
    function test_rawCall_never_forwards_less_to_a_delegated_account() public {
        address payable eoa = payable(address(0xA11CE));
        vm.etch(eoa, abi.encodePacked(hex"ef0100", address(t)));
        uint256 g = 500_000;
        bytes memory payload = abi.encodeCall(IReach.call, (eoa, abi.encodeCall(Target.gasGiven, ()), g, 1 wei));
        (, uint256 plenty) = _gasGivenAt(payload, 5_000_000, eoa);
        require(plenty >= g, "callee received all of g");
        uint256 lo = g; // fails
        uint256 hi = 5_000_000; // succeeds
        while (lo + 1 < hi) {
            uint256 mid = (lo + hi) / 2;
            (bool ok,) = _gasGivenAt(payload, mid, eoa);
            if (ok) hi = mid;
            else lo = mid;
        }
        (bool accepted, uint256 given) = _gasGivenAt(payload, hi, eoa);
        require(accepted, "succeeds at the boundary");
        emit Forwarded(hi, plenty, given);
        require(given == plenty, "outer call succeeded but forwarded less than g");
    }

    event Forwarded(uint256 gasLimit, uint256 withPlenty, uint256 atTheBoundary);

    function _gasGivenAt(bytes memory payload, uint256 gasLimit, address eoa) internal returns (bool, uint256) {
        vm.cool(eoa);
        vm.cool(address(t));
        vm.cool(address(c));
        (bool ok, bytes memory ret) = address(c).call{value: 1 wei, gas: gasLimit}(payload);
        if (!ok) return (false, 0);
        IReach.Result memory r = abi.decode(ret, (IReach.Result));
        require(r.ok, "outer call succeeded but the inner call failed");
        return (true, abi.decode(r.data, (uint256)));
    }

    function test_rawCall_cannot_target_a_tracked_token() public {
        // An approval would let the spender take the contract's tokens later, unseen.
        bytes memory payload = abi.encodeCall(
            IReach.call, (payable(address(tok)), abi.encodeCall(Token.approve, (address(this), type(uint256).max)), 100_000, 0)
        );
        (bool ok,) = address(c).call(payload);
        require(!ok, "a raw call to a tracked token must revert");
        require(tok.allowance(address(c), address(this)) == 0, "no approval was made");
    }

    function test_rawCall_callee_out_of_gas_is_a_failure_not_a_revert() public {
        IReach.Result memory r = c.call(payable(address(t)), abi.encodeCall(Target.burn, ()), 30_000, 0);
        require(!r.ok, "callee ran out of its own gas");
    }

    function test_rawCall_cannot_reenter() public {
        Reenter re = new Reenter(c);
        IReach.Result memory r = c.call(payable(address(re)), abi.encodeCall(Reenter.go, ()), 200_000, 0);
        require(!r.ok, "re-entry into the Reach contract is refused");
    }

    function test_rawCall_plain_transfer_to_account() public {
        address payable eoa = payable(address(0xBEEF));
        IReach.Result memory r = c.call{value: 3 wei}(eoa, "", 0, 3 wei);
        require(r.ok, "transfer succeeds");
        require(eoa.balance == 3 wei, "account credited");
    }

    function test_rawCall_address_target() public {
        // `send` takes an Address, which Contract.fromAddress could not convert for an account.
        address payable eoa = payable(address(0xCAFE));
        require(c.send{value: 5 wei}(eoa, 5 wei), "send succeeds");
        require(eoa.balance == 5 wei, "account credited");
        // A target that rejects the payment: the call fails and the payment comes back.
        uint256 before = address(this).balance;
        require(!c.send{value: 5 wei}(payable(address(t)), 5 wei), "Target has no receive()");
        require(address(this).balance == before, "payment refunded");
    }
}
