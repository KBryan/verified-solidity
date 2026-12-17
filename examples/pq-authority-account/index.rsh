'reach 0.1';

// PQAuthorityAccount: a smart account whose authority is held by post-quantum,
// stateful hash-based keys (RFC 8554 LMS, single level, SHA-256, M = N = 32).
// Ported from the Solidity PQAuthorityAccount and LmsVerifier.
//
// Authority is explicit (a Merkle-committed scope per grant), bounded (value,
// uses, time), revocable (grant chains, epochs) and single-use (each LMS leaf
// authorises at most one operation).
//
// It accepts the same keys, key IDs, EIP-712 digests and LMS signatures as the
// original, so off-chain signing is unchanged. Its ABI differs:
//
// + Every operation goes through one function, `submit(op, auth)`, where `op`
//   is one of Execute, ApproveTyped, Grant, Revoke, Rotate and Invalidate.
//   Reach gives every API function its own copy of the code it runs, so six
//   functions would carry six copies of the code they share.
// + The LMS verifier is a contract of its own (verifier.rsh), whose address
//   the deployer gives; the original links it in as a library. Together they
//   are over the EIP-170 contract size limit.
// + The public key and signature are given as typed fields rather than bytes,
//   and each scope proof as a fixed-size array with a length.
// + Invalidate takes its nonces as the packed 32-byte words of the original's
//   `uint256[]`, which is also what the original hashes.
// + Events carry the same values, but no indexed topics.
// + A failed check reverts with a message rather than a custom error.
//
// Limits the original does not have: a scope proof has at most MERKLE_DEPTH
// nodes, and one Invalidate covers at most MAX_INVALIDATE nonces.

import { PubKey, Sig, u32 } from './lms.rsh';

const MAX_DEPTH = 4;
const MERKLE_DEPTH = 16;
const MAX_INVALIDATE = 8;

const U32_MAX = 4294967295;
const U64_MAX = 18446744073709551615;

// keccak256 constants from the original (see foundry-test for the check that they match).
const SCOPE_CALL = Bytes.fromHex('0x65c3fbf400d9ef0eaa907ed8788f7f485564baa908bfbc6e24e2b760cbb8bc65');
const SCOPE_TRANSFER = Bytes.fromHex('0x9164dd1567924d1ac92d44f774775b885f4029bddab10c5668b93669aed6c176');
const SCOPE_APPROVE = Bytes.fromHex('0x2aecd801a87a4664f522e3e1699c7679a7c41b66f191d8bb56f964f555c799ec');
const SCOPE_DELEGATE = Bytes.fromHex('0x1cc661747c989093767b2d15f2015434b1bcf6824156169a1efa4a11dab7d4b5');
const EXECUTE_TYPEHASH = Bytes.fromHex('0x4a171d70259259f92d14151e9bf2dcf1050e141f56ff3b426205b7eec65abe3e');
const APPROVE_TYPEHASH = Bytes.fromHex('0x22d7e201e0cfdf7772e65b7ffe7db43ac99ffe5f284687439609093c2493f067');
const GRANT_TYPEHASH = Bytes.fromHex('0xd6d3f03291491979ded9e1be1b510f23beae8b4f7a3fba71d0dfadcd74123845');
const REVOKE_TYPEHASH = Bytes.fromHex('0x4da29af8f17ab5a9ef2e61ba62675e50eb9657094c32de9ffdaea46e01df3268');
const ROTATE_TYPEHASH = Bytes.fromHex('0xf9515b7bbaf2faebe29cdf2c93c413731e55aac204f6a5bd185ee719316b2d89');
const INVALIDATE_TYPEHASH = Bytes.fromHex('0xf26300c3c3e49543a6d3cda0c4e0f3ce68e29a1d70fa690198ba99000dd0a836');
const DOMAIN_TYPEHASH = Bytes.fromHex('0x8b73c3c69bb8fe3d512ecc4cf759cc79239f7b179b0ffacaa9a75d522b39400f');
const NAME_HASH = Bytes.fromHex('0x1e315a5bcfad6ec7257a425baa73570b845bc86fc59f65c0267e5eb771e8f0ea'); // "PQAA"
const VERSION_HASH = Bytes.fromHex('0xc89efdaa54c0f20c7adf612882df0950f5a951637e0307cdcb4c672f298b8bc6'); // "1"

// The `opType` of the Authorised event: the operation's name as a left-aligned bytes32.
const OP_EXECUTE = Bytes.fromHex('0x4578656375746500000000000000000000000000000000000000000000000000');
const OP_APPROVE = Bytes.fromHex('0x417070726f766554797065640000000000000000000000000000000000000000');
const OP_GRANT = Bytes.fromHex('0x4772616e74000000000000000000000000000000000000000000000000000000');
const OP_REVOKE = Bytes.fromHex('0x5265766f6b650000000000000000000000000000000000000000000000000000');
const OP_ROTATE = Bytes.fromHex('0x526f746174650000000000000000000000000000000000000000000000000000');
const OP_INVALIDATE = Bytes.fromHex('0x496e76616c696461746500000000000000000000000000000000000000000000');

const ZERO32 = Bytes.fromHex('0x0000000000000000000000000000000000000000000000000000000000000000');
const ZERO28 = Bytes.fromHex('0x00000000000000000000000000000000000000000000000000000000');
const ALG_LMS_SHA256 = Bytes.fromHex('0x01');
const EIP191_PREFIX = Bytes.fromHex('0x1901');
const ERC1271_MAGIC = Bytes.fromHex('0x1626ba7e');
const ERC1271_FAIL = Bytes.fromHex('0xffffffff');

// ───────────────────────────── types ─────────────────────────────

// The types of the ABI are Structs, whose field order is the one given here.
// The code reads them as objects, via Struct.toObject. PubKey and Sig, the
// LMS key and signature, are in lms.rsh.

// A scope proof: the first `len` of `nodes`.
const Proof = Struct([
  ['len', UInt],
  ['nodes', Array(Bytes(32), MERKLE_DEPTH)],
]);

// proofs[i] is the scope proof for chain level i (i = 0 is the authorising
// grant itself); only the first nProofs are used. nProofs is 0 for the master.
const Auth = Struct([
  ['publicKey', PubKey],
  ['signature', Sig],
  ['nProofs', UInt],
  ['proofs', Array(Proof, MAX_DEPTH)],
]);

const ExecuteReq = Struct([
  ['grantId', UInt],
  ['nonce', UInt],
  ['target', Address],
  ['value', UInt],
  ['data', BytesDyn],
  ['callGas', UInt],
  ['deadline', UInt],
]);

const ApproveReq = Struct([
  ['grantId', UInt],
  ['nonce', UInt],
  ['domainSeparator', Bytes(32)],
  ['typeHash', Bytes(32)],
  ['encodedData', BytesDyn],
  ['approvalExpiry', UInt],
  ['deadline', UInt],
]);

const GrantReq = Struct([
  ['grantId', UInt],
  ['nonce', UInt],
  ['delegateKeyId', Bytes(32)],
  ['scopeRoot', Bytes(32)],
  ['maxValuePerCall', UInt],
  ['valueBudget', UInt],
  ['maxUses', UInt],
  ['validAfter', UInt],
  ['validUntil', UInt],
  ['deadline', UInt],
]);

const RevokeReq = Struct([
  ['grantId', UInt],
  ['nonce', UInt],
  ['targetGrantId', UInt],
  ['deadline', UInt],
]);

const RotateReq = Struct([
  ['grantId', UInt],
  ['nonce', UInt],
  ['newKeyId', Bytes(32)],
  ['deadline', UInt],
]);

// targetNonces: the nonces as packed 32-byte big-endian words.
const InvalidateReq = Struct([
  ['grantId', UInt],
  ['nonce', UInt],
  ['targetNonces', BytesDyn],
  ['deadline', UInt],
]);

const Op = Data({
  Execute: ExecuteReq,
  ApproveTyped: ApproveReq,
  Grant: GrantReq,
  Revoke: RevokeReq,
  Rotate: RotateReq,
  Invalidate: InvalidateReq,
});

const Result = Data({
  Executed: Tuple(Bool, BytesDyn),
  Approved: Bytes(32),
  Granted: UInt,
  Done: Null,
});

const Grant = Struct([
  ['parent', UInt],
  ['keyId', Bytes(32)],
  ['scopeRoot', Bytes(32)],
  ['maxValuePerCall', UInt],
  ['valueBudget', UInt],
  ['validAfter', UInt],
  ['validUntil', UInt],
  ['epoch', UInt],
  ['usesLeft', UInt],
  ['depth', UInt],
  ['revoked', Bool],
]);

const Approval = Struct([
  ['grantId', UInt],
  ['epoch', UInt],
  ['expiry', UInt],
]);

const zeroGrant = Grant.fromObject({
  parent: 0,
  keyId: ZERO32,
  scopeRoot: ZERO32,
  maxValuePerCall: 0,
  valueBudget: 0,
  validAfter: 0,
  validUntil: 0,
  epoch: 0,
  usesLeft: 0,
  depth: 0,
  revoked: false,
});

const zeroApproval = Approval.fromObject({ grantId: 0, epoch: 0, expiry: 0 });
const obj = (x) => Struct.toObject(x);

// ───────────────────────────── encoding ─────────────────────────────

const u256 = (x) => Bytes.fromUInt(x, 32);

const keyIdOf = (pk) =>
  keccak256(ALG_LMS_SHA256, u32(pk.levels), u32(pk.lmsType), u32(pk.otsType), pk.I, pk.T1);

// OpenZeppelin StandardMerkleTree leaf encoding: keccak(keccak(item)).
const leafOf = (itemHash) => keccak256(itemHash);

const structHashOf = (op) => {
  switch (op) {
    case Execute:
      return keccak256(
        EXECUTE_TYPEHASH, u256(obj(op).grantId), u256(obj(op).nonce), Bytes.fromAddress(obj(op).target),
        u256(obj(op).value), keccak256(obj(op).data), u256(obj(op).callGas), u256(obj(op).deadline));
    case ApproveTyped:
      return keccak256(
        APPROVE_TYPEHASH, u256(obj(op).grantId), u256(obj(op).nonce), obj(op).domainSeparator, obj(op).typeHash,
        keccak256(obj(op).encodedData), u256(obj(op).approvalExpiry), u256(obj(op).deadline));
    case Grant:
      return keccak256(
        GRANT_TYPEHASH, u256(obj(op).grantId), u256(obj(op).nonce), obj(op).delegateKeyId, obj(op).scopeRoot,
        u256(obj(op).maxValuePerCall), u256(obj(op).valueBudget), u256(obj(op).maxUses),
        u256(obj(op).validAfter), u256(obj(op).validUntil), u256(obj(op).deadline));
    case Revoke:
      return keccak256(
        REVOKE_TYPEHASH, u256(obj(op).grantId), u256(obj(op).nonce), u256(obj(op).targetGrantId), u256(obj(op).deadline));
    case Rotate:
      return keccak256(
        ROTATE_TYPEHASH, u256(obj(op).grantId), u256(obj(op).nonce), obj(op).newKeyId, u256(obj(op).deadline));
    case Invalidate:
      return keccak256(
        INVALIDATE_TYPEHASH, u256(obj(op).grantId), u256(obj(op).nonce), keccak256(obj(op).targetNonces),
        u256(obj(op).deadline));
  }
};

// [grantId, nonce, deadline, opType] of an operation.
const headerOf = (op) => {
  switch (op) {
    case Execute: return [obj(op).grantId, obj(op).nonce, obj(op).deadline, OP_EXECUTE];
    case ApproveTyped: return [obj(op).grantId, obj(op).nonce, obj(op).deadline, OP_APPROVE];
    case Grant: return [obj(op).grantId, obj(op).nonce, obj(op).deadline, OP_GRANT];
    case Revoke: return [obj(op).grantId, obj(op).nonce, obj(op).deadline, OP_REVOKE];
    case Rotate: return [obj(op).grantId, obj(op).nonce, obj(op).deadline, OP_ROTATE];
    case Invalidate: return [obj(op).grantId, obj(op).nonce, obj(op).deadline, OP_INVALIDATE];
  }
};

const domainSeparator = () =>
  keccak256(DOMAIN_TYPEHASH, NAME_HASH, VERSION_HASH, u256(getChainId()), Bytes.fromAddress(getAddress()));

const hashTypedData = (structHash) =>
  keccak256(EIP191_PREFIX, domainSeparator(), structHash);

// ───────────────────────────── Merkle proofs ─────────────────────────────

// OpenZeppelin MerkleProof with sorted pairs.
const hashPair = (a, b) =>
  (Bytes.toUInt(a) < Bytes.toUInt(b)) ? keccak256(a, b) : keccak256(b, a);

const merkleRoot = (proof, leaf) =>
  Array.range(MERKLE_DEPTH).reduce(leaf, (acc, k) =>
    (k < proof.len) ? hashPair(acc, proof.nodes[k]) : acc);

// ───────────────────────────── the account ─────────────────────────────

export const main = Reach.App(() => {
  setOptions({ connectors: [ETH] });

  const Deployer = Participant('Deployer', {
    masterKeyId: Bytes(32),
    verifier: Contract,
    ready: Fun([], Null),
  });
  const P = API({
    submit: Fun([Op, Auth], Result),
  });
  const V = View({
    masterKeyId: Bytes(32),
    epoch: UInt,
    nextGrantId: UInt,
    isValidSignature: Fun([Bytes(32), BytesDyn], Bytes(4)),
    keyIdOf: Fun([PubKey], Bytes(32)),
    isNonceUsed: Fun([Bytes(32), UInt], Bool),
    getGrant: Fun([UInt], Grant),
    getApproval: Fun([Bytes(32)], Approval),
    isLive: Fun([UInt], Bool),
    domainSeparator: Fun([], Bytes(32)),
    hashTypedData: Fun([Bytes(32)], Bytes(32)),
    structHash: Fun([Op], Bytes(32)),
  });
  const E = Events({
    Authorised: [Bytes(32), UInt, UInt, Bytes(32)],
    Executed: [UInt, Address, UInt, Bool],
    TypedApproval: [Bytes(32), UInt, UInt],
    GrantCreated: [UInt, UInt, Bytes(32), Bytes(32)],
    GrantRevoked: [UInt, UInt],
    MasterRotated: [Bytes(32), UInt],
    LeafInvalidated: [Bytes(32), UInt],
  });
  init();

  Deployer.only(() => {
    const initialMasterKeyId = declassify(interact.masterKeyId);
    const verifier = declassify(interact.verifier);
    check(initialMasterKeyId != ZERO32, "InvalidParameters");
    interact.ready();
  });
  Deployer.publish(initialMasterKeyId, verifier);
  check(initialMasterKeyId != ZERO32, "InvalidParameters");
  E.MasterRotated(initialMasterKeyId, 0);

  // The LMS verifier, deployed from verifier.rsh. The account trusts its
  // answer, as it trusts the deployer's choice of master key.
  const lms = remote(verifier, {
    verifySingleLevel: Fun([PubKey, Sig, Bytes(32)], Bool),
  });

  // (keyId, nonce / 256) -> a bit per nonce
  const used = new Map(Tuple(Bytes(32), UInt), UInt256);
  const grants = new Map(UInt, Grant);
  const approvals = new Map(Bytes(32), Approval);

  const grantOf = (id) => obj(fromSome(grants[id], zeroGrant));
  const approvalOf = (d) => obj(fromSome(approvals[d], zeroApproval));

  const usedBits = (keyId, nonce) => fromSome(used[[keyId, nonce / 256]], UInt256(0));
  const isNonceUsed = (keyId, nonce) =>
    ((usedBits(keyId, nonce) >> UInt256(nonce % 256)) & UInt256(1)) == UInt256(1);
  const markUsed = (keyId, nonce) => {
    used[[keyId, nonce / 256]] = usedBits(keyId, nonce) | (UInt256(1) << UInt256(nonce % 256));
  };

  // Every grant on the chain from id up is known, unrevoked, of this epoch and
  // inside its window at time now. Chains are at most MAX_DEPTH long.
  const isLiveAt = (now, epoch, id) => {
    const [live, end] = Array.range(MAX_DEPTH).reduce([true, id], ([ok, cur], step) => {
      const g = grantOf(cur);
      const bad = (cur != 0) && (g.keyId == ZERO32 || g.revoked || g.epoch != epoch
        || now < g.validAfter || now > g.validUntil);
      return [ok && !bad, g.parent];
    });
    void end;
    return live;
  };

  // g is the master (0), grant a itself, or an ancestor of a.
  const atOrAbove = (g, a) => {
    const [found, end] = Array.range(MAX_DEPTH).reduce([false, a], ([f, cur], step) =>
      [f || (cur != 0 && cur == g), grantOf(cur).parent]);
    void end;
    return g == 0 || found;
  };

  const approvalValid = (now, epoch, a) =>
    a.expiry != 0 && now <= a.expiry && a.epoch == epoch
      && (a.grantId == 0 || isLiveAt(now, epoch, a.grantId));

  // Section 6.1: check the deadline, key and signature, then consume (keyId, nonce).
  const authenticate = (now, masterKeyId, op, auth) => {
    const [grantId, nonce, deadline, opType] = headerOf(op);
    enforce(now <= deadline, "Expired");
    const pk = obj(auth.publicKey);
    const keyId = keyIdOf(pk);
    const expected = (grantId == 0) ? masterKeyId : grantOf(grantId).keyId;
    enforce(grantId == 0 || expected != ZERO32, "UnknownGrant");
    enforce(keyId == expected, "WrongKey");
    enforce(!isNonceUsed(keyId, nonce), "NonceUsed");
    // The verifier reverts on a bad signature; it returns true otherwise.
    const valid = lms.verifySingleLevel(auth.publicKey, auth.signature, hashTypedData(structHashOf(op)));
    enforce(valid, "BadSignature");
    enforce(obj(auth.signature).q == nonce, "BadSignature");
    markUsed(keyId, nonce);
    E.Authorised(keyId, nonce, grantId, opType);
    return keyId;
  };

  // The walks below only read: a loop whose body writes to a map is unrolled,
  // but a pure one is a loop in the contract. Each returns the ids it visited
  // (0 for a step past the end of the chain) and their new entries, which
  // `writeGrants` then stores. A grant's parent has a smaller id, so a chain
  // visits each grant once, and writing after the walk is the same as
  // writing during it.
  const writeGrants = (ids, gs) => {
    Array.range(MAX_DEPTH).forEach((i) => {
      if (ids[i] != 0) {
        grants[ids[i]] = gs[i];
      }
    });
  };
  // Functions, so the arrays are built inside `submit`, once per call: an
  // array bound before the loop is kept in the contract's state, saved and
  // loaded on every call, and the optimizer points later equal arrays (such
  // as `Array.range(MAX_DEPTH)`) at it too.
  const noIds = () => Array.replicate(MAX_DEPTH, 0);
  const noGrants = () => Array.replicate(MAX_DEPTH, zeroGrant);

  // Section 6.2: check every grant on the chain, and take one use and `value` from each.
  const authorise = (now, epoch, grantId, leaf, value, auth, noI, noG) => {
    const [last, levels, ids, gs] = Array.range(MAX_DEPTH).reduce(
      [grantId, 0, noI, noG], ([cur, level, ids0, gs0], step) => {
      const on = cur != 0;
      const g = grantOf(cur);
      enforce(!on || g.keyId != ZERO32, "UnknownGrant");
      enforce(!on || !g.revoked, "Revoked");
      enforce(!on || g.epoch == epoch, "StaleEpoch");
      enforce(!on || now >= g.validAfter, "OutsideWindow");
      enforce(!on || now <= g.validUntil, "OutsideWindow");
      enforce(!on || g.usesLeft != 0, "UsesExhausted");
      enforce(!on || value <= g.maxValuePerCall, "ValueExceeded");
      enforce(!on || value <= g.valueBudget, "ValueExceeded");
      enforce(!on || level < auth.nProofs, "BadProofCount");
      // level <= step < MAX_DEPTH, so the index is in range either way.
      const proof = obj(auth.proofs[level]);
      enforce(!on || proof.len <= MERKLE_DEPTH, "OutOfScope");
      enforce(!on || merkleRoot(proof, leaf) == g.scopeRoot, "OutOfScope");
      const g1 = Grant.fromObject({
        ...g,
        usesLeft: g.usesLeft - (on ? 1 : 0),
        valueBudget: g.valueBudget - (on ? value : 0),
      });
      return on
        ? [g.parent, level + 1, ids0.set(step, cur), gs0.set(step, g1)]
        : [cur, level, ids0, gs0];
    });
    enforce(last == 0, "DepthExceeded");
    enforce(levels == auth.nProofs, "BadProofCount");
    writeGrants(ids, gs);
  };

  const refundValue = (grantId, value, noI, noG) => {
    const [end, ids, gs] = Array.range(MAX_DEPTH).reduce(
      [grantId, noI, noG], ([cur, ids0, gs0], step) => {
      const on = cur != 0;
      const g = grantOf(cur);
      enforce(!on || g.valueBudget <= UInt.max - value, "refund overflow");
      const g1 = Grant.fromObject({ ...g, valueBudget: g.valueBudget + (on ? value : 0) });
      return on ? [g.parent, ids0.set(step, cur), gs0.set(step, g1)] : [cur, ids0, gs0];
    });
    void end;
    writeGrants(ids, gs);
  };

  // Empty calldata is a plain transfer and has its own scope item, so that
  // permission to send value never covers calldata whose selector is 0x00000000.
  const callLeaf = (target, data) => {
    const len = BytesDyn.length(data);
    if (len == 0) {
      return leafOf(keccak256(SCOPE_TRANSFER, Bytes.fromAddress(target)));
    } else {
      enforce(len >= 4, "BadCalldata");
      return leafOf(keccak256(SCOPE_CALL, Bytes.fromAddress(target), BytesDyn.slice(data, 0, 4), ZERO28));
    }
  };

  const [masterKeyId, epoch, nextGrantId] =
    parallelReduce([initialMasterKeyId, 0, 1])
      .define(() => {
        V.masterKeyId.set(masterKeyId);
        V.epoch.set(epoch);
        V.nextGrantId.set(nextGrantId);
        // ERC-1271. No cryptography here: the signature was verified, and its leaf consumed, in ApproveTyped.
        V.isValidSignature.set((hash, signature) => {
          void signature;
          return approvalValid(thisViewSecs(), epoch, approvalOf(hash)) ? ERC1271_MAGIC : ERC1271_FAIL;
        });
        V.keyIdOf.set((pk) => keyIdOf(obj(pk)));
        V.isNonceUsed.set((keyId, nonce) => isNonceUsed(keyId, nonce));
        V.getGrant.set((id) => Grant.fromObject(grantOf(id)));
        V.getApproval.set((d) => Approval.fromObject(approvalOf(d)));
        V.isLive.set((id) => isLiveAt(thisViewSecs(), epoch, id));
        V.domainSeparator.set(() => domainSeparator());
        V.hashTypedData.set((structHash) => hashTypedData(structHash));
        V.structHash.set((op) => structHashOf(op));
      })
      .invariant(nextGrantId >= 1)
      .while(true)
      // Every rejection below uses `enforce`, not `check`: a caller cannot
      // know the block time or make a forged signature pass, so these are
      // run-time reverts, as in the original, rather than claims that an
      // honest caller never fails them. Later proofs still rely on them.
      .api_(P.submit, (op, authS) => {
        return [(k) => {
          const auth = obj(authS);
          const now = thisConsensusSecs();
          const noI = noIds();
          const noG = noGrants();
          // `switch` rebinds the name it switches on to the variant's value, so
          // `pre` and `req` become the request while `op` stays the whole operation.
          // First the checks the original makes before it authenticates: the
          // ranges its ABI decoder enforces, `MasterOnly`, and the nonce list.
          const pre = op;
          switch (pre) {
            case Execute: {
              enforce(obj(pre).deadline <= U64_MAX, "InvalidParameters");
            }
            case ApproveTyped: {
              enforce(obj(pre).deadline <= U64_MAX, "InvalidParameters");
              enforce(obj(pre).approvalExpiry <= U64_MAX, "InvalidParameters");
            }
            case Grant: {
              const r = obj(pre);
              enforce(r.deadline <= U64_MAX, "InvalidParameters");
              enforce(r.maxUses <= U32_MAX, "InvalidParameters");
              enforce(r.validAfter <= U64_MAX, "InvalidParameters");
              enforce(r.validUntil <= U64_MAX, "InvalidParameters");
            }
            case Revoke: {
              enforce(obj(pre).deadline <= U64_MAX, "InvalidParameters");
            }
            case Rotate: {
              enforce(obj(pre).grantId == 0, "MasterOnly");
              enforce(obj(pre).deadline <= U64_MAX, "InvalidParameters");
            }
            case Invalidate: {
              const len = BytesDyn.length(obj(pre).targetNonces);
              enforce(len != 0, "InvalidParameters");
              enforce(len % 32 == 0, "InvalidParameters");
              enforce(len <= 32 * MAX_INVALIDATE, "InvalidParameters");
              enforce(obj(pre).deadline <= U64_MAX, "InvalidParameters");
            }
          }
          // One call site, so the LMS verifier is compiled and verified once.
          const keyId = authenticate(now, masterKeyId, op, auth);
          // One call site for the grant walk too. Like the original, the leaf
          // (and so `BadCalldata`) is computed only for a grant's operation.
          const grantId = headerOf(op)[0];
          if (grantId != 0) {
            // [does the operation spend the grant's scope, leaf, value]
            const [scoped, leaf, value] = (() => {
              const sc = op;
              switch (sc) {
                case Execute:
                  return [true, callLeaf(obj(sc).target, obj(sc).data), obj(sc).value];
                case ApproveTyped:
                  return [true, leafOf(keccak256(SCOPE_APPROVE, obj(sc).domainSeparator, obj(sc).typeHash)), 0];
                case Grant:
                  return [true, leafOf(keccak256(SCOPE_DELEGATE)), 0];
                case Revoke: return [false, ZERO32, 0];
                case Rotate: return [false, ZERO32, 0];
                case Invalidate: return [false, ZERO32, 0];
              }
            })();
            if (scoped) {
              authorise(now, epoch, grantId, leaf, value, auth, noI, noG);
            }
          }
          const req = op;
          switch (req) {
            case Execute: {
              const r = obj(req);
              // Take in network tokens sent to the account outside of `submit`.
              const untracked = getUntrackedFunds();
              void untracked;
              // A call the account cannot pay for fails, as a CALL would.
              const [ok, ret] = (() => {
                if (r.value <= balance()) {
                  return Contract.rawCall(r.target).pay(r.value)(r.data, r.callGas);
                } else {
                  return [false, BytesDyn('')];
                }
              })();
              if (!ok && r.grantId != 0 && r.value != 0) {
                refundValue(r.grantId, r.value, noI, noG);
              }
              E.Executed(r.grantId, r.target, r.value, ok);
              k(Result.Executed([ok, ret]));
              return [masterKeyId, epoch, nextGrantId];
            }
            case ApproveTyped: {
              const r = obj(req);
              enforce(r.approvalExpiry > now, "InvalidParameters");
              const approvalDigest = keccak256(EIP191_PREFIX, r.domainSeparator, keccak256(r.typeHash, r.encodedData));
              // A valid approval may be replaced only through its own grant or one above it.
              const prev = approvalOf(approvalDigest);
              enforce(!(approvalValid(now, epoch, prev) && !atOrAbove(r.grantId, prev.grantId)), "AlreadyApproved");
              approvals[approvalDigest] = Approval.fromObject({ grantId: r.grantId, epoch, expiry: r.approvalExpiry });
              E.TypedApproval(approvalDigest, r.grantId, r.approvalExpiry);
              k(Result.Approved(approvalDigest));
              return [masterKeyId, epoch, nextGrantId];
            }
            case Grant: {
              const r = obj(req);
              const depth = (() => {
                if (r.grantId != 0) {
                  const parentDepth = grantOf(r.grantId).depth;
                  enforce(parentDepth < MAX_DEPTH, "DepthExceeded");
                  return parentDepth + 1;
                } else {
                  return 1;
                }
              })();
              enforce(r.delegateKeyId != ZERO32, "InvalidParameters");
              enforce(r.validAfter < r.validUntil, "InvalidParameters");
              enforce(r.maxUses != 0, "InvalidParameters");
              enforce(nextGrantId < UInt.max, "InvalidParameters");
              const id = nextGrantId;
              grants[id] = Grant.fromObject({
                parent: r.grantId,
                keyId: r.delegateKeyId,
                scopeRoot: r.scopeRoot,
                maxValuePerCall: r.maxValuePerCall,
                valueBudget: r.valueBudget,
                validAfter: r.validAfter,
                validUntil: r.validUntil,
                epoch,
                usesLeft: r.maxUses,
                depth,
                revoked: false,
              });
              E.GrantCreated(id, r.grantId, r.delegateKeyId, r.scopeRoot);
              k(Result.Granted(id));
              return [masterKeyId, epoch, id + 1];
            }
            case Revoke: {
              const r = obj(req);
              const g = grantOf(r.targetGrantId);
              enforce(g.keyId != ZERO32, "UnknownGrant");
              enforce(r.grantId == 0 || atOrAbove(r.grantId, r.targetGrantId), "NotAncestor");
              grants[r.targetGrantId] = Grant.fromObject({ ...g, revoked: true });
              E.GrantRevoked(r.targetGrantId, r.grantId);
              k(Result.Done(null));
              return [masterKeyId, epoch, nextGrantId];
            }
            case Rotate: {
              const r = obj(req);
              enforce(r.newKeyId != ZERO32, "InvalidParameters");
              enforce(epoch < U64_MAX, "InvalidParameters");
              E.MasterRotated(r.newKeyId, epoch + 1);
              k(Result.Done(null));
              return [r.newKeyId, epoch + 1, nextGrantId];
            }
            case Invalidate: {
              const r = obj(req);
              const len = BytesDyn.length(r.targetNonces);
              // Checked above too; repeated so the slices below are proven in bounds.
              enforce(len % 32 == 0, "InvalidParameters");
              enforce(len <= 32 * MAX_INVALIDATE, "InvalidParameters");
              enforce(len != 0, "InvalidParameters");
              // Leaves that are already used are skipped, so a cancel that loses the race still lands.
              // One `if` per step, around the event alone: see `authorise`. A
              // step past the end reads the first nonce again, which is then used.
              Array.range(MAX_INVALIDATE).forEach((i) => {
                const inList = 32 * i < len;
                const nonce = UInt(Bytes.toUInt(BytesDyn.slice(r.targetNonces, inList ? 32 * i : 0, 32)), true);
                const fresh = inList && !isNonceUsed(keyId, nonce);
                markUsed(keyId, nonce);
                if (fresh) {
                  E.LeafInvalidated(keyId, nonce);
                }
              });
              k(Result.Done(null));
              return [masterKeyId, epoch, nextGrantId];
            }
          }
        }];
      });

  transfer(balance()).to(Deployer);
  commit();
  exit();
});
