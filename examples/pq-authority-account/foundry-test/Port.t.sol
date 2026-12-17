// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.30;

// Differential test: every scenario runs on the original PQAuthorityAccount and
// on the Reach port, which calls the LMS verifier deployed from
// build/verifier.main.sol, with the same keys and nonces, and checks that they
// accept and reject the same operations and end in the same state.
// PortTest runs them on the account to deploy (build/index.main.sol), and
// PortInspectTest on its `inspect` build (build/index.inspect.sol), whose
// extra views of the account's maps let the tests compare all of its state. LMS signatures come from lms.py through the ffi cheatcode; lms.py is
// itself checked against the original LmsVerifier in testSignerMatchesOriginal.
// No forge-std dependency: run.sh assembles an offline scratch project.

import {ReachContract as AccountMain} from "../src/index.main.sol";
import {ReachContract as AccountInspect} from "../src/index.inspect.sol";
import {ReachContract as VerifierContract} from "../src/verifier.main.sol";
import {PQAuthorityAccount} from "../src/original/PQAuthorityAccount.sol";
import {LmsVerifier} from "../src/original/LmsVerifier.sol";

/// The port's ABI. Reach encodes a Data value as a struct of a `which` enum
/// and one `_Name` field per variant, in alphabetical order.
interface IPort {
    struct PubKey {
        uint256 levels;
        uint256 lmsType;
        uint256 otsType;
        bytes16 I;
        bytes32 T1;
    }

    struct Sig {
        uint256 levels;
        uint256 q;
        uint256 otsType;
        bytes32 C;
        bytes y;
        uint256 lmsType;
        bytes path;
    }

    struct Proof {
        uint256 len;
        bytes32[16] nodes;
    }

    struct Auth {
        PubKey publicKey;
        Sig signature;
        uint256 nProofs;
        Proof[4] proofs;
    }

    struct ExecuteReq {
        uint256 grantId;
        uint256 nonce;
        address target;
        uint256 value;
        bytes data;
        uint256 callGas;
        uint256 deadline;
    }

    struct ApproveReq {
        uint256 grantId;
        uint256 nonce;
        bytes32 domainSeparator;
        bytes32 typeHash;
        bytes encodedData;
        uint256 approvalExpiry;
        uint256 deadline;
    }

    struct GrantReq {
        uint256 grantId;
        uint256 nonce;
        bytes32 delegateKeyId;
        bytes32 scopeRoot;
        uint256 maxValuePerCall;
        uint256 valueBudget;
        uint256 maxUses;
        uint256 validAfter;
        uint256 validUntil;
        uint256 deadline;
    }

    struct InvalidateReq {
        uint256 grantId;
        uint256 nonce;
        bytes targetNonces;
        uint256 deadline;
    }

    struct RevokeReq {
        uint256 grantId;
        uint256 nonce;
        uint256 targetGrantId;
        uint256 deadline;
    }

    struct RotateReq {
        uint256 grantId;
        uint256 nonce;
        bytes32 newKeyId;
        uint256 deadline;
    }

    // which: 0 ApproveTyped, 1 Execute, 2 Grant, 3 Invalidate, 4 Revoke, 5 Rotate
    struct Op {
        uint8 which;
        ApproveReq _ApproveTyped;
        ExecuteReq _Execute;
        GrantReq _Grant;
        InvalidateReq _Invalidate;
        RevokeReq _Revoke;
        RotateReq _Rotate;
    }

    struct ExecResult {
        bool elem0;
        bytes elem1;
    }

    // which: 0 Approved, 1 Done, 2 Executed, 3 Granted
    struct Result {
        uint8 which;
        bytes32 _Approved;
        bool _Done;
        ExecResult _Executed;
        uint256 _Granted;
    }

    struct Grant {
        uint256 parent;
        bytes32 keyId;
        bytes32 scopeRoot;
        uint256 maxValuePerCall;
        uint256 valueBudget;
        uint256 validAfter;
        uint256 validUntil;
        uint256 epoch;
        uint256 usesLeft;
        uint256 depth;
        bool revoked;
    }

    struct Approval {
        uint256 grantId;
        uint256 epoch;
        uint256 expiry;
    }

    function submit(Op calldata op, Auth calldata auth) external payable returns (Result memory);
    function masterKeyId() external view returns (bytes32);
    function epoch() external view returns (uint256);
    function nextGrantId() external view returns (uint256);
    function isValidSignature(bytes32 hash, bytes calldata signature) external view returns (bytes4);
    // Only in the `inspect` build.
    function isNonceUsed(bytes32 keyId, uint256 nonce) external view returns (bool);
    function getGrant(uint256 id) external view returns (Grant memory);
    function getApproval(bytes32 digest) external view returns (Approval memory);
    function isLive(uint256 id) external view returns (bool);
}

/// The original account's pure helpers, which the verifier offers.
interface IHelpers {
    function keyIdOf(IPort.PubKey calldata pk) external view returns (bytes32);
    function structHash(IPort.Op calldata op) external view returns (bytes32);
    function domainSeparator(address account) external view returns (bytes32);
    function hashTypedData(address account, bytes32 structHash) external view returns (bytes32);
}

interface Vm {
    function ffi(string[] calldata) external returns (bytes memory);
    function warp(uint256) external;
    function toString(uint256) external pure returns (string memory);
    function toString(bytes32) external pure returns (string memory);
    function toString(bytes calldata) external pure returns (string memory);
}

contract Target {
    uint256 public last;

    function echo(uint256 x) external payable returns (uint256) {
        last = x;
        return x * 2;
    }

    function fail() external payable {
        revert("nope");
    }
}

contract LmsHarness {
    function verify(bytes calldata pub, bytes calldata sig, bytes32 digest) external view returns (bool, uint256) {
        return LmsVerifier.verifySingleLevel(pub, sig, digest);
    }
}

abstract contract PortTestBase {
    /// The creation code of the port, and whether it has the `inspect` views.
    function portCode() internal pure virtual returns (bytes memory);
    function inspectable() internal pure virtual returns (bool);

    Vm constant vm = Vm(address(uint160(uint256(keccak256("hevm cheat code")))));
    string constant LMS_PY = "lms.py";

    uint256 constant T0 = 1_800_000_000;
    uint256 constant FAR = T0 + 365 days;

    PQAuthorityAccount orig;
    IPort port;
    Target target;
    address payable constant EOA = payable(address(0xBEEF));

    // A signing key: lms.py derives it from the seed.
    struct Key {
        uint256 ots;
        uint256 lms;
        bytes32 seed;
        uint256 nextQ;
    }

    Key master;

    // Scope proofs per chain level, for the original (dynamic) and the port (fixed).
    bytes32[][] noProofs;

    // ───────────────────────────── setup ─────────────────────────────

    function setUpPair(uint256 ots, uint256 lms) internal {
        vm.warp(T0);
        master = Key(ots, lms, keccak256(abi.encode("master", ots, lms)), 0);
        bytes32 mk = keyIdOfKey(master);
        orig = new PQAuthorityAccount(mk);
        address a = deploy(abi.encodePacked(portCode(), abi.encode(uint256(0), mk, verifier())));
        require(a != address(0), "port deploy failed");
        port = IPort(a);
        target = new Target();
        (bool s1,) = address(orig).call{value: 10 ether}("");
        (bool s2,) = address(port).call{value: 10 ether}("");
        require(s1 && s2, "funding failed");
        require(port.masterKeyId() == orig.masterKeyId(), "master key differs");
    }

    // One LMS verifier serves every port the tests deploy.
    address lmsVerifier;

    function verifier() internal returns (address) {
        if (lmsVerifier == address(0)) {
            lmsVerifier = deploy(abi.encodePacked(type(VerifierContract).creationCode, abi.encode(uint256(0))));
            require(lmsVerifier != address(0), "verifier deploy failed");
        }
        return lmsVerifier;
    }

    function helpers() internal view returns (IHelpers) {
        return IHelpers(lmsVerifier);
    }

    function deploy(bytes memory code) internal returns (address a) {
        assembly {
            a := create(0, add(code, 32), mload(code))
        }
    }

    // ───────────────────────────── signing ─────────────────────────────

    function pubOf(Key memory k) internal returns (bytes memory) {
        string[] memory a = new string[](6);
        a[0] = "python3";
        a[1] = LMS_PY;
        a[2] = "pub";
        a[3] = vm.toString(k.ots);
        a[4] = vm.toString(k.lms);
        a[5] = vm.toString(k.seed);
        return vm.ffi(a);
    }

    function keyIdOfKey(Key memory k) internal returns (bytes32) {
        return keccak256(abi.encodePacked(uint8(1), pubOf(k)));
    }

    function sign(Key memory k, uint256 q, bytes32 digest) internal returns (bytes memory pub, bytes memory sig) {
        string[] memory a = new string[](8);
        a[0] = "python3";
        a[1] = LMS_PY;
        a[2] = "sign";
        a[3] = vm.toString(k.ots);
        a[4] = vm.toString(k.lms);
        a[5] = vm.toString(k.seed);
        a[6] = vm.toString(q);
        a[7] = vm.toString(digest);
        (pub, sig) = abi.decode(vm.ffi(a), (bytes, bytes));
    }

    // ───────────────────────────── byte parsing ─────────────────────────────

    function rd(bytes memory b, uint256 off, uint256 n) internal pure returns (uint256 v) {
        for (uint256 i = 0; i < n; i++) {
            v = (v << 8) | uint8(b[off + i]);
        }
    }

    function sub(bytes memory b, uint256 off, uint256 len) internal pure returns (bytes memory r) {
        r = new bytes(len);
        for (uint256 i = 0; i < len; i++) {
            r[i] = b[off + i];
        }
    }

    function w32(bytes memory b, uint256 off) internal pure returns (bytes32 v) {
        assembly {
            v := mload(add(add(b, 32), off))
        }
    }

    function toPub(bytes memory pub) internal pure returns (IPort.PubKey memory pk) {
        pk.levels = rd(pub, 0, 4);
        pk.lmsType = rd(pub, 4, 4);
        pk.otsType = rd(pub, 8, 4);
        pk.I = bytes16(w32(pub, 12));
        pk.T1 = w32(pub, 28);
    }

    function pOf(uint256 ots) internal pure returns (uint256) {
        return ots == 1 ? 265 : ots == 2 ? 133 : ots == 3 ? 67 : 34;
    }

    function toSig(bytes memory sig) internal pure returns (IPort.Sig memory s) {
        s.levels = rd(sig, 0, 4);
        s.q = rd(sig, 4, 4);
        s.otsType = rd(sig, 8, 4);
        s.C = w32(sig, 12);
        uint256 p = pOf(s.otsType);
        s.y = sub(sig, 44, 32 * p);
        s.lmsType = rd(sig, 44 + 32 * p, 4);
        uint256 pathOff = 48 + 32 * p;
        s.path = sub(sig, pathOff, sig.length - pathOff);
    }

    function toPortAuth(bytes memory pub, bytes memory sig, bytes32[][] memory proofs)
        internal
        pure
        returns (IPort.Auth memory a)
    {
        a.publicKey = toPub(pub);
        a.signature = toSig(sig);
        a.nProofs = proofs.length;
        for (uint256 i = 0; i < proofs.length; i++) {
            a.proofs[i].len = proofs[i].length;
            for (uint256 j = 0; j < proofs[i].length; j++) {
                a.proofs[i].nodes[j] = proofs[i][j];
            }
        }
    }

    // ───────────────────────────── struct hashes (as in the original) ─────────────────────────────

    function execHash(PQAuthorityAccount.ExecuteRequest memory r) internal view returns (bytes32) {
        return keccak256(
            abi.encode(
                orig.EXECUTE_TYPEHASH(), r.grantId, r.nonce, r.target, r.value, keccak256(r.data), r.callGas, r.deadline
            )
        );
    }

    function approveHash(PQAuthorityAccount.ApproveRequest memory r) internal view returns (bytes32) {
        return keccak256(
            abi.encode(
                orig.APPROVE_TYPEHASH(),
                r.grantId,
                r.nonce,
                r.domainSeparator,
                r.typeHash,
                keccak256(r.encodedData),
                r.approvalExpiry,
                r.deadline
            )
        );
    }

    function revokeHash(uint256 grantId, uint256 nonce, uint256 targetGrantId, uint64 deadline)
        internal
        view
        returns (bytes32)
    {
        return keccak256(abi.encode(orig.REVOKE_TYPEHASH(), grantId, nonce, targetGrantId, deadline));
    }

    function rotateHash(uint256 grantId, uint256 nonce, bytes32 newKeyId, uint64 deadline)
        internal
        view
        returns (bytes32)
    {
        return keccak256(abi.encode(orig.ROTATE_TYPEHASH(), grantId, nonce, newKeyId, deadline));
    }

    function invalidateHash(uint256 grantId, uint256 nonce, uint256[] memory ns, uint64 deadline)
        internal
        view
        returns (bytes32)
    {
        return keccak256(abi.encode(orig.INVALIDATE_TYPEHASH(), grantId, nonce, keccak256(abi.encodePacked(ns)), deadline));
    }

    function portDigest(bytes32 sh) internal view returns (bytes32) {
        return keccak256(abi.encodePacked(hex"1901", helpers().domainSeparator(address(port)), sh));
    }

    // ───────────────────────────── ops, on both accounts ─────────────────────────────

    struct Outcome {
        bool okOrig;
        bool okPort;
        bytes retOrig;
        bytes retPort;
        uint256 gasOrig;
        uint256 gasPort;
    }

    function callBoth(bytes memory origCall, bytes memory portCall) internal returns (Outcome memory o) {
        uint256 g = gasleft();
        (o.okOrig, o.retOrig) = address(orig).call(origCall);
        o.gasOrig = g - gasleft();
        g = gasleft();
        (o.okPort, o.retPort) = address(port).call(portCall);
        o.gasPort = g - gasleft();
        require(o.okOrig == o.okPort, o.okOrig ? "port rejected what the original accepted" : "port accepted what the original rejected");
    }

    function emptyOp() internal pure returns (IPort.Op memory op) {}

    function portExecute(PQAuthorityAccount.ExecuteRequest memory r) internal pure returns (IPort.Op memory op) {
        op.which = 1;
        op._Execute = IPort.ExecuteReq(r.grantId, r.nonce, r.target, r.value, r.data, r.callGas, r.deadline);
    }

    function execute(Key storage k, PQAuthorityAccount.ExecuteRequest memory r, bytes32[][] memory proofs)
        internal
        returns (Outcome memory o)
    {
        IPort.Op memory op = portExecute(r);
        bytes32 sh = execHash(r);
        require(helpers().structHash(op) == sh, "Execute struct hash differs");
        (bytes memory pub, bytes memory sigO) = sign(k, r.nonce, orig.hashTypedData(sh));
        (, bytes memory sigP) = sign(k, r.nonce, portDigest(sh));
        o = callBoth(
            abi.encodeCall(orig.execute, (r, PQAuthorityAccount.Auth(pub, sigO, proofs))),
            abi.encodeCall(port.submit, (op, toPortAuth(pub, sigP, proofs)))
        );
        if (o.okOrig) {
            (bool s, bytes memory res) = abi.decode(o.retOrig, (bool, bytes));
            IPort.Result memory pr = abi.decode(o.retPort, (IPort.Result));
            require(pr.which == 2, "Execute result kind");
            require(pr._Executed.elem0 == s, "call success differs");
            require(keccak256(pr._Executed.elem1) == keccak256(res), "call result differs");
        }
    }

    function approve(Key storage k, PQAuthorityAccount.ApproveRequest memory r, bytes32[][] memory proofs)
        internal
        returns (Outcome memory o)
    {
        IPort.Op memory op;
        op.which = 0;
        op._ApproveTyped =
            IPort.ApproveReq(r.grantId, r.nonce, r.domainSeparator, r.typeHash, r.encodedData, r.approvalExpiry, r.deadline);
        bytes32 sh = approveHash(r);
        require(helpers().structHash(op) == sh, "ApproveTyped struct hash differs");
        (bytes memory pub, bytes memory sigO) = sign(k, r.nonce, orig.hashTypedData(sh));
        (, bytes memory sigP) = sign(k, r.nonce, portDigest(sh));
        o = callBoth(
            abi.encodeCall(orig.approveTyped, (r, PQAuthorityAccount.Auth(pub, sigO, proofs))),
            abi.encodeCall(port.submit, (op, toPortAuth(pub, sigP, proofs)))
        );
        if (o.okOrig) {
            bytes32 d = abi.decode(o.retOrig, (bytes32));
            IPort.Result memory pr = abi.decode(o.retPort, (IPort.Result));
            require(pr.which == 0 && pr._Approved == d, "approval digest differs");
        }
    }

    function grant(Key storage k, PQAuthorityAccount.GrantRequest memory r, bytes32[][] memory proofs)
        internal
        returns (Outcome memory o)
    {
        IPort.Op memory op;
        op.which = 2;
        op._Grant = IPort.GrantReq(
            r.grantId,
            r.nonce,
            r.delegateKeyId,
            r.scopeRoot,
            r.maxValuePerCall,
            r.valueBudget,
            r.maxUses,
            r.validAfter,
            r.validUntil,
            r.deadline
        );
        bytes32 sh = orig.grantStructHash(r);
        require(helpers().structHash(op) == sh, "Grant struct hash differs");
        (bytes memory pub, bytes memory sigO) = sign(k, r.nonce, orig.hashTypedData(sh));
        (, bytes memory sigP) = sign(k, r.nonce, portDigest(sh));
        o = callBoth(
            abi.encodeCall(orig.grant, (r, PQAuthorityAccount.Auth(pub, sigO, proofs))),
            abi.encodeCall(port.submit, (op, toPortAuth(pub, sigP, proofs)))
        );
        if (o.okOrig) {
            uint256 id = abi.decode(o.retOrig, (uint256));
            IPort.Result memory pr = abi.decode(o.retPort, (IPort.Result));
            require(pr.which == 3 && pr._Granted == id, "grant id differs");
        }
    }

    function revoke(Key storage k, uint256 grantId, uint256 nonce, uint256 targetGrantId) internal returns (Outcome memory o) {
        IPort.Op memory op;
        op.which = 4;
        op._Revoke = IPort.RevokeReq(grantId, nonce, targetGrantId, FAR);
        bytes32 sh = revokeHash(grantId, nonce, targetGrantId, uint64(FAR));
        require(helpers().structHash(op) == sh, "Revoke struct hash differs");
        (bytes memory pub, bytes memory sigO) = sign(k, nonce, orig.hashTypedData(sh));
        (, bytes memory sigP) = sign(k, nonce, portDigest(sh));
        o = callBoth(
            abi.encodeCall(orig.revoke, (grantId, nonce, targetGrantId, uint64(FAR), PQAuthorityAccount.Auth(pub, sigO, noProofs))),
            abi.encodeCall(port.submit, (op, toPortAuth(pub, sigP, noProofs)))
        );
    }

    function rotate(Key storage k, uint256 grantId, uint256 nonce, bytes32 newKeyId) internal returns (Outcome memory o) {
        IPort.Op memory op;
        op.which = 5;
        op._Rotate = IPort.RotateReq(grantId, nonce, newKeyId, FAR);
        bytes32 sh = rotateHash(grantId, nonce, newKeyId, uint64(FAR));
        require(helpers().structHash(op) == sh, "Rotate struct hash differs");
        (bytes memory pub, bytes memory sigO) = sign(k, nonce, orig.hashTypedData(sh));
        (, bytes memory sigP) = sign(k, nonce, portDigest(sh));
        o = callBoth(
            abi.encodeCall(orig.rotate, (grantId, nonce, newKeyId, uint64(FAR), PQAuthorityAccount.Auth(pub, sigO, noProofs))),
            abi.encodeCall(port.submit, (op, toPortAuth(pub, sigP, noProofs)))
        );
    }

    function invalidate(Key storage k, uint256 grantId, uint256 nonce, uint256[] memory ns) internal returns (Outcome memory o) {
        IPort.Op memory op;
        op.which = 3;
        op._Invalidate = IPort.InvalidateReq(grantId, nonce, abi.encodePacked(ns), FAR);
        bytes32 sh = invalidateHash(grantId, nonce, ns, uint64(FAR));
        require(helpers().structHash(op) == sh, "Invalidate struct hash differs");
        (bytes memory pub, bytes memory sigO) = sign(k, nonce, orig.hashTypedData(sh));
        (, bytes memory sigP) = sign(k, nonce, portDigest(sh));
        o = callBoth(
            abi.encodeCall(orig.invalidate, (grantId, nonce, ns, uint64(FAR), PQAuthorityAccount.Auth(pub, sigO, noProofs))),
            abi.encodeCall(port.submit, (op, toPortAuth(pub, sigP, noProofs)))
        );
    }

    // ───────────────────────────── state comparison ─────────────────────────────

    // The account's maps can be read only in the `inspect` build.
    function sameGrant(uint256 id) internal view {
        if (!inspectable()) return;
        PQAuthorityAccount.Grant memory a = orig.getGrant(id);
        IPort.Grant memory b = port.getGrant(id);
        require(
            a.parent == b.parent && a.keyId == b.keyId && a.scopeRoot == b.scopeRoot
                && a.maxValuePerCall == b.maxValuePerCall && a.valueBudget == b.valueBudget
                && a.validAfter == b.validAfter && a.validUntil == b.validUntil && a.epoch == b.epoch
                && a.usesLeft == b.usesLeft && a.depth == b.depth && a.revoked == b.revoked,
            "grant differs"
        );
        require(orig.isLive(id) == port.isLive(id), "liveness differs");
    }

    function sameState(bytes32[] memory keys, uint256 maxNonce, uint256 maxGrant) internal view {
        require(orig.masterKeyId() == port.masterKeyId(), "master key differs");
        require(orig.epoch() == port.epoch(), "epoch differs");
        require(orig.nextGrantId() == port.nextGrantId(), "next grant id differs");
        for (uint256 i = 0; i < keys.length && inspectable(); i++) {
            for (uint256 n = 0; n <= maxNonce; n++) {
                require(orig.isNonceUsed(keys[i], n) == port.isNonceUsed(keys[i], n), "nonce state differs");
            }
        }
        for (uint256 g = 0; g <= maxGrant; g++) {
            sameGrant(g);
        }
        require(address(orig).balance == address(port).balance, "balance differs");
    }

    // ───────────────────────────── Merkle trees (OpenZeppelin StandardMerkleTree shape) ─────────────────────────────

    function leafOf(bytes memory item) internal pure returns (bytes32) {
        return keccak256(bytes.concat(keccak256(item)));
    }

    function hashPair(bytes32 a, bytes32 b) internal pure returns (bytes32) {
        return a < b ? keccak256(abi.encodePacked(a, b)) : keccak256(abi.encodePacked(b, a));
    }

    /// Root of a tree over `leaves` (padded with the last leaf to a power of two), and the proof of leaf `idx`.
    function tree(bytes32[] memory leaves, uint256 idx) internal pure returns (bytes32 root, bytes32[] memory proof) {
        uint256 n = 1;
        uint256 depth = 0;
        while (n < leaves.length) {
            n *= 2;
            depth++;
        }
        bytes32[] memory level = new bytes32[](n);
        for (uint256 i = 0; i < n; i++) {
            level[i] = leaves[i < leaves.length ? i : leaves.length - 1];
        }
        proof = new bytes32[](depth);
        uint256 d = 0;
        while (n > 1) {
            proof[d++] = level[idx ^ 1];
            for (uint256 i = 0; i < n / 2; i++) {
                level[i] = hashPair(level[2 * i], level[2 * i + 1]);
            }
            n /= 2;
            idx /= 2;
        }
        root = level[0];
    }

    function callItem(address t, bytes4 sel) internal pure returns (bytes32) {
        return leafOf(abi.encode(keccak256("pqaa.scope.call"), t, sel));
    }

    function transferItem(address t) internal pure returns (bytes32) {
        return leafOf(abi.encode(keccak256("pqaa.scope.transfer"), t));
    }

    function delegateItem() internal pure returns (bytes32) {
        return leafOf(abi.encode(keccak256("pqaa.scope.delegate")));
    }

    function approveItem(bytes32 ds, bytes32 th) internal pure returns (bytes32) {
        return leafOf(abi.encode(keccak256("pqaa.scope.approve"), ds, th));
    }

    function one(bytes32[] memory p) internal pure returns (bytes32[][] memory ps) {
        ps = new bytes32[][](1);
        ps[0] = p;
    }

    function two(bytes32[] memory p0, bytes32[] memory p1) internal pure returns (bytes32[][] memory ps) {
        ps = new bytes32[][](2);
        ps[0] = p0;
        ps[1] = p1;
    }

    // ───────────────────────────── tests ─────────────────────────────

    /// lms.py makes signatures the original LmsVerifier accepts, for every parameter set.
    function testSignerMatchesOriginal() public {
        LmsHarness h = new LmsHarness();
        uint8[2][6] memory params = [[1, 5], [2, 6], [3, 7], [4, 8], [4, 9], [1, 9]];
        for (uint256 i = 0; i < params.length; i++) {
            Key memory k = Key(params[i][0], params[i][1], keccak256(abi.encode(i)), 0);
            bytes32 m = keccak256(abi.encode("message", i));
            (bytes memory pub, bytes memory sig) = sign(k, 5, m);
            (bool ok, uint256 q) = h.verify(pub, sig, m);
            require(ok && q == 5, "original rejects lms.py signature");
            (ok,) = h.verify(pub, sig, ~m);
            require(!ok, "original accepts a wrong message");
        }
    }

    function plainSend(uint256 grantId, uint256 nonce, uint256 value) internal view returns (PQAuthorityAccount.ExecuteRequest memory) {
        return PQAuthorityAccount.ExecuteRequest(grantId, nonce, EOA, value, "", 0, uint64(FAR));
    }

    /// The master sends value, for every LM-OTS type and several tree heights.
    function testMasterExecuteAllParams() public {
        uint8[2][6] memory params = [[1, 5], [2, 6], [3, 7], [4, 5], [4, 9], [1, 9]];
        for (uint256 i = 0; i < params.length; i++) {
            setUpPair(params[i][0], params[i][1]);
            uint256 before = EOA.balance;
            Outcome memory o = execute(master, plainSend(0, 3, 1 ether), noProofs);
            require(o.okOrig, "master execute failed");
            require(EOA.balance == before + 2 ether, "value not sent by both");
            emit Gas(params[i][0], params[i][1], o.gasOrig, o.gasPort);
            // The leaf is now used: a replay is rejected by both.
            o = execute(master, plainSend(0, 3, 1 ether), noProofs);
            require(!o.okOrig, "replay accepted");
            bytes32[] memory keys = new bytes32[](1);
            keys[0] = port.masterKeyId();
            sameState(keys, 7, 0);
        }
    }

    event Gas(uint256 ots, uint256 lms, uint256 original, uint256 port);

    function testExecuteCallAndFailure() public {
        setUpPair(3, 5);
        PQAuthorityAccount.ExecuteRequest memory r = PQAuthorityAccount.ExecuteRequest(
            0, 0, address(target), 5, abi.encodeCall(Target.echo, (21)), 100_000, uint64(FAR)
        );
        Outcome memory o = execute(master, r, noProofs);
        require(o.okOrig, "echo failed");
        require(target.last() == 21, "echo not called");
        // A failing call consumes the leaf but does not revert.
        r = PQAuthorityAccount.ExecuteRequest(0, 1, address(target), 0, abi.encodeCall(Target.fail, ()), 100_000, uint64(FAR));
        o = execute(master, r, noProofs);
        require(o.okOrig, "failed call reverted");
        // More value than the account holds: the call fails, as a CALL would.
        r = PQAuthorityAccount.ExecuteRequest(0, 2, EOA, 100 ether, "", 0, uint64(FAR));
        o = execute(master, r, noProofs);
        require(o.okOrig, "unpayable call reverted");
        // Too little gas for callGas: reverts, consuming nothing.
        // (forge's gas limit is 2^63 - 1)
        r = PQAuthorityAccount.ExecuteRequest(0, 3, address(target), 0, abi.encodeCall(Target.echo, (1)), 1e19, uint64(FAR));
        o = execute(master, r, noProofs);
        require(!o.okOrig, "underfunded call accepted");
        bytes32[] memory keys = new bytes32[](1);
        keys[0] = port.masterKeyId();
        sameState(keys, 7, 0);
    }

    function testRejections() public {
        setUpPair(3, 5);
        // Expired.
        PQAuthorityAccount.ExecuteRequest memory r = plainSend(0, 0, 1);
        r.deadline = uint64(T0 - 1);
        require(!execute(master, r, noProofs).okOrig, "expired accepted");
        // Unknown grant.
        require(!execute(master, plainSend(7, 0, 1), noProofs).okOrig, "unknown grant accepted");
        // Wrong key.
        Key storage other = master;
        Key memory saved = master;
        other.seed = keccak256("someone else");
        require(!execute(other, plainSend(0, 0, 1), noProofs).okOrig, "wrong key accepted");
        master = saved;
        // Signature for another nonce.
        r = plainSend(0, 1, 1);
        IPort.Op memory op = portExecute(r);
        bytes32 sh = execHash(r);
        (bytes memory pub, bytes memory sigO) = sign(master, 2, orig.hashTypedData(sh));
        (, bytes memory sigP) = sign(master, 2, portDigest(sh));
        Outcome memory o = callBoth(
            abi.encodeCall(orig.execute, (r, PQAuthorityAccount.Auth(pub, sigO, noProofs))),
            abi.encodeCall(port.submit, (op, toPortAuth(pub, sigP, noProofs)))
        );
        require(!o.okOrig, "nonce mismatch accepted");
        // A corrupted signature.
        (pub, sigO) = sign(master, 1, orig.hashTypedData(sh));
        (, sigP) = sign(master, 1, portDigest(sh));
        sigO[100] ^= 0x01;
        sigP[100] ^= 0x01;
        o = callBoth(
            abi.encodeCall(orig.execute, (r, PQAuthorityAccount.Auth(pub, sigO, noProofs))),
            abi.encodeCall(port.submit, (op, toPortAuth(pub, sigP, noProofs)))
        );
        require(!o.okOrig, "corrupted signature accepted");
        // Master operations ignore proofs.
        require(execute(master, plainSend(0, 1, 1), one(new bytes32[](0))).okOrig, "master with proofs rejected");
        bytes32[] memory keys = new bytes32[](1);
        keys[0] = port.masterKeyId();
        sameState(keys, 7, 0);
    }

    function testGrantDelegateExecute() public {
        setUpPair(3, 5);
        Key memory d = Key(4, 5, keccak256("delegate"), 0);
        bytes32 dk = keyIdOfKey(d);
        bytes32[] memory leaves = new bytes32[](3);
        leaves[0] = callItem(address(target), Target.echo.selector);
        leaves[1] = callItem(address(target), Target.fail.selector);
        leaves[2] = transferItem(EOA);
        (bytes32 root,) = tree(leaves, 0);
        PQAuthorityAccount.GrantRequest memory g =
            PQAuthorityAccount.GrantRequest(0, 0, dk, root, 1 ether, 3 ether, 3, uint64(T0 - 1), uint64(FAR), uint64(FAR));
        require(grant(master, g, noProofs).okOrig, "grant failed");
        sameGrant(1);
        Key storage ds = master; // reuse a storage slot for the delegate key
        Key memory savedMaster = master;
        ds.ots = d.ots;
        ds.lms = d.lms;
        ds.seed = d.seed;

        (, bytes32[] memory pEcho) = tree(leaves, 0);
        (, bytes32[] memory pFail) = tree(leaves, 1);
        (, bytes32[] memory pSend) = tree(leaves, 2);
        // In scope, within limits.
        Outcome memory o = execute(
            ds,
            PQAuthorityAccount.ExecuteRequest(1, 0, address(target), 0.5 ether, abi.encodeCall(Target.echo, (3)), 100_000, uint64(FAR)),
            one(pEcho)
        );
        require(o.okOrig, "delegate echo failed");
        emit Gas(d.ots, d.lms, o.gasOrig, o.gasPort);
        sameGrant(1);
        // A failing call is refunded its value but uses a use.
        o = execute(
            ds,
            PQAuthorityAccount.ExecuteRequest(1, 1, address(target), 0.5 ether, abi.encodeCall(Target.fail, ()), 100_000, uint64(FAR)),
            one(pFail)
        );
        require(o.okOrig, "delegate fail reverted");
        sameGrant(1);
        // Over the per-call limit.
        require(!execute(ds, plainSend(1, 2, 2 ether), one(pSend)).okOrig, "over per-call limit accepted");
        // Out of scope: a proof for another item.
        require(!execute(ds, plainSend(1, 2, 1), one(pEcho)).okOrig, "out of scope accepted");
        // Wrong number of proofs.
        require(!execute(ds, plainSend(1, 2, 1), noProofs).okOrig, "missing proof accepted");
        require(!execute(ds, plainSend(1, 2, 1), two(pSend, pSend)).okOrig, "extra proof accepted");
        // Last use.
        require(execute(ds, plainSend(1, 2, 1 ether), one(pSend)).okOrig, "last use failed");
        require(!execute(ds, plainSend(1, 3, 1), one(pSend)).okOrig, "exhausted grant accepted");
        sameGrant(1);
        master = savedMaster;
        bytes32[] memory keys = new bytes32[](2);
        keys[0] = port.masterKeyId();
        keys[1] = dk;
        sameState(keys, 7, 2);
    }

    function testDelegationChainRevokeAndDepth() public {
        setUpPair(3, 5);
        bytes32[] memory leaves = new bytes32[](2);
        leaves[0] = delegateItem();
        leaves[1] = transferItem(EOA);
        (bytes32 root, bytes32[] memory pDel) = tree(leaves, 0);
        (, bytes32[] memory pSend) = tree(leaves, 1);
        Key[5] memory ks;
        bytes32[] memory keys = new bytes32[](6);
        keys[0] = port.masterKeyId();
        for (uint256 i = 0; i < 5; i++) {
            ks[i] = Key(3, 5, keccak256(abi.encode("chain", i)), 0);
            keys[i + 1] = keyIdOfKey(ks[i]);
        }
        Key memory savedMaster = master;
        // master -> g1 -> g2 -> g3 -> g4, each by the previous key; g5 would be depth 5.
        bytes32[][] memory proofs = noProofs;
        for (uint256 i = 0; i < 5; i++) {
            PQAuthorityAccount.GrantRequest memory g = PQAuthorityAccount.GrantRequest(
                i, 0, keys[i + 1], root, 1 ether, 5 ether, 5, uint64(T0 - 1), uint64(FAR), uint64(FAR)
            );
            Outcome memory o = grant(master, g, proofs);
            require(o.okOrig == (i < 4), "depth limit differs from expectation");
            master.ots = ks[i].ots;
            master.lms = ks[i].lms;
            master.seed = ks[i].seed;
            bytes32[][] memory next = new bytes32[][](i + 1);
            for (uint256 j = 0; j <= i; j++) {
                next[j] = pDel;
            }
            proofs = next;
        }
        // The depth-4 key (g4) sends value through the whole chain.
        master.seed = ks[3].seed;
        bytes32[][] memory chain = new bytes32[][](4);
        for (uint256 j = 0; j < 4; j++) {
            chain[j] = pSend;
        }
        Outcome memory o2 = execute(master, plainSend(4, 1, 0.25 ether), chain);
        require(o2.okOrig, "depth-4 execute failed");
        emit Gas(4, 4, o2.gasOrig, o2.gasPort);
        // g3's key may not revoke g2, its parent; g1's key may revoke g3.
        master.seed = ks[2].seed;
        require(!revoke(master, 3, 1, 2).okOrig, "revoke of an ancestor accepted");
        master.seed = ks[0].seed;
        require(revoke(master, 1, 1, 3).okOrig, "revoke by an ancestor failed");
        require(!orig.isLive(4), "descendant of a revoked grant is live");
        require(!inspectable() || !port.isLive(4), "port: descendant of a revoked grant is live");
        master = savedMaster;
        sameState(keys, 7, 5);
    }

    function testApproveTypedRotateInvalidate() public {
        setUpPair(3, 5);
        bytes32 ds = keccak256("some domain");
        bytes32 th = keccak256("Permit(...)");
        PQAuthorityAccount.ApproveRequest memory a =
            PQAuthorityAccount.ApproveRequest(0, 0, ds, th, hex"1234", uint64(T0 + 100), uint64(FAR));
        Outcome memory o = approve(master, a, noProofs);
        require(o.okOrig, "approve failed");
        bytes32 digest = abi.decode(o.retOrig, (bytes32));
        require(port.isValidSignature(digest, "") == bytes4(0x1626ba7e), "port: approval not valid");
        require(orig.isValidSignature(digest, "") == bytes4(0x1626ba7e), "orig: approval not valid");
        require(port.isValidSignature(~digest, "") == bytes4(0xffffffff), "port: unknown digest valid");
        // A grant with the approve item may not replace the master's approval.
        Key memory d = Key(3, 5, keccak256("approver"), 0);
        bytes32[] memory leaves = new bytes32[](2);
        leaves[0] = approveItem(ds, th);
        leaves[1] = transferItem(EOA);
        (bytes32 root, bytes32[] memory pA) = tree(leaves, 0);
        require(
            grant(master, PQAuthorityAccount.GrantRequest(0, 1, keyIdOfKey(d), root, 0, 0, 5, uint64(T0 - 1), uint64(FAR), uint64(FAR)), noProofs).okOrig,
            "grant failed"
        );
        Key memory savedMaster = master;
        master.seed = d.seed;
        a.grantId = 1;
        a.nonce = 0;
        require(!approve(master, a, one(pA)).okOrig, "replacement by a grant accepted");
        master = savedMaster;
        // After it expires, anyone in scope may approve again.
        vm.warp(T0 + 101);
        require(port.isValidSignature(digest, "") == bytes4(0xffffffff), "port: expired approval valid");
        master.seed = d.seed;
        a.approvalExpiry = uint64(T0 + 1000);
        require(approve(master, a, one(pA)).okOrig, "approval after expiry failed");
        master = savedMaster;
        if (inspectable()) {
            IPort.Approval memory pa = port.getApproval(digest);
            PQAuthorityAccount.Approval memory oa = orig.getApproval(digest);
            require(pa.grantId == oa.grantId && pa.epoch == oa.epoch && pa.expiry == oa.expiry, "approval differs");
        }
        // Invalidate leaves of the master key, including one already used.
        uint256[] memory ns = new uint256[](3);
        ns[0] = 0;
        ns[1] = 5;
        ns[2] = 300;
        require(invalidate(master, 0, 2, ns).okOrig, "invalidate failed");
        require(orig.isNonceUsed(orig.masterKeyId(), 300), "nonce 300 not invalidated");
        require(!inspectable() || port.isNonceUsed(port.masterKeyId(), 300), "port: nonce 300 not invalidated");
        require(!execute(master, plainSend(0, 5, 1), noProofs).okOrig, "invalidated nonce accepted");
        // Rotate: master only; bumps the epoch, which ends grants and approvals.
        master.seed = d.seed;
        require(!rotate(master, 1, 1, keccak256("k")).okOrig, "rotate by a grant accepted");
        master = savedMaster;
        Key memory nk = Key(4, 6, keccak256("new master"), 0);
        require(rotate(master, 0, 3, keyIdOfKey(nk)).okOrig, "rotate failed");
        require(port.isValidSignature(digest, "") == bytes4(0xffffffff), "port: approval survives rotation");
        require(!orig.isLive(1), "grant survives rotation");
        require(!inspectable() || !port.isLive(1), "port: grant survives rotation");
        bytes32[] memory keys = new bytes32[](3);
        keys[0] = keyIdOfKey(savedMaster);
        keys[1] = keyIdOfKey(d);
        keys[2] = keyIdOfKey(nk);
        sameState(keys, 7, 2);
        // The new master works.
        master = nk;
        require(execute(master, plainSend(0, 0, 1), noProofs).okOrig, "new master rejected");
    }

    function testViews() public {
        setUpPair(4, 6);
        bytes memory pub = pubOf(master);
        require(helpers().keyIdOf(toPub(pub)) == orig.keyIdOf(pub), "keyIdOf differs");
        bytes32 expected = keccak256(
            abi.encode(
                keccak256("EIP712Domain(string name,string version,uint256 chainId,address verifyingContract)"),
                keccak256("PQAA"),
                keccak256("1"),
                block.chainid,
                address(port)
            )
        );
        require(helpers().domainSeparator(address(port)) == expected, "domain separator");
        require(
            helpers().hashTypedData(address(port), bytes32(uint256(7))) == portDigest(bytes32(uint256(7))),
            "hashTypedData"
        );
        require(orig.SCOPE_CALL() == keccak256("pqaa.scope.call"), "constants");
    }
}

/// The account to deploy, which must fit EIP-170.
contract PortTest is PortTestBase {
    function portCode() internal pure override returns (bytes memory) {
        return type(AccountMain).creationCode;
    }

    function inspectable() internal pure override returns (bool) {
        return false;
    }

    function testFitsEip170() public {
        setUpPair(1, 5);
        require(address(port).code.length <= 24576, "port runtime code over EIP-170");
    }
}

/// The `inspect` build, whose views of the maps let sameState compare them.
contract PortInspectTest is PortTestBase {
    function portCode() internal pure override returns (bytes memory) {
        return type(AccountInspect).creationCode;
    }

    function inspectable() internal pure override returns (bool) {
        return true;
    }
}
