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
// + For the same reason, the original's pure helpers (keyIdOf, structHash,
//   domainSeparator, hashTypedData) are views of the verifier, and its views
//   of the account's maps are only in the `inspect` build, for tests.
// + The public key and signature are given as typed fields rather than bytes,
//   and each scope proof as a fixed-size array with a length.
// + Invalidate takes its nonces as the packed 32-byte words of the original's
//   `uint256[]`, which is also what the original hashes.
// + Events carry the same values, but no indexed topics.
// + A failed check reverts with a message rather than a custom error.
//
// Limits the original does not have: a scope proof has at most MERKLE_DEPTH
// nodes, and one Invalidate covers at most MAX_INVALIDATE nonces.

import { PubKey, Sig } from './lms.rsh';
import { EIP191_PREFIX, Op, obj, keyIdOf, structHashOf, hashTypedDataOf } from './encoding.rsh';

const MAX_DEPTH = 4;
const MERKLE_DEPTH = 16;
const MAX_INVALIDATE = 8;

const U32_MAX = 4294967295;
const U64_MAX = 18446744073709551615;

// keccak256 constants from the original (see foundry-test for the check that they match).
// The EIP-712 ones are in encoding.rsh.
const SCOPE_CALL = Bytes.fromHex('0x65c3fbf400d9ef0eaa907ed8788f7f485564baa908bfbc6e24e2b760cbb8bc65');
const SCOPE_TRANSFER = Bytes.fromHex('0x9164dd1567924d1ac92d44f774775b885f4029bddab10c5668b93669aed6c176');
const SCOPE_APPROVE = Bytes.fromHex('0x2aecd801a87a4664f522e3e1699c7679a7c41b66f191d8bb56f964f555c799ec');
const SCOPE_DELEGATE = Bytes.fromHex('0x1cc661747c989093767b2d15f2015434b1bcf6824156169a1efa4a11dab7d4b5');

// The `opType` of the Authorised event: the operation's name as a left-aligned bytes32.
const OP_EXECUTE = Bytes.fromHex('0x4578656375746500000000000000000000000000000000000000000000000000');
const OP_APPROVE = Bytes.fromHex('0x417070726f766554797065640000000000000000000000000000000000000000');
const OP_GRANT = Bytes.fromHex('0x4772616e74000000000000000000000000000000000000000000000000000000');
const OP_REVOKE = Bytes.fromHex('0x5265766f6b650000000000000000000000000000000000000000000000000000');
const OP_ROTATE = Bytes.fromHex('0x526f746174650000000000000000000000000000000000000000000000000000');
const OP_INVALIDATE = Bytes.fromHex('0x496e76616c696461746500000000000000000000000000000000000000000000');

const ZERO32 = Bytes.fromHex('0x0000000000000000000000000000000000000000000000000000000000000000');
const ZERO28 = Bytes.fromHex('0x00000000000000000000000000000000000000000000000000000000');
const ERC1271_MAGIC = Bytes.fromHex('0x1626ba7e');
const ERC1271_FAIL = Bytes.fromHex('0xffffffff');

// ───────────────────────────── types ─────────────────────────────

// The types of the ABI are Structs, whose field order is the one given here.
// The code reads them as objects, via Struct.toObject. PubKey and Sig, the
// LMS key and signature, are in lms.rsh; the operations are in encoding.rsh.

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

// ───────────────────────────── encoding ─────────────────────────────

// OpenZeppelin StandardMerkleTree leaf encoding: keccak(keccak(item)).
const leafOf = (itemHash) => keccak256(itemHash);

const hashTypedData = (structHash) => hashTypedDataOf(getAddress(), structHash);

// ───────────────────────────── Merkle proofs ─────────────────────────────

// OpenZeppelin MerkleProof with sorted pairs.
const hashPair = (a, b) =>
  (Bytes.toUInt(a) < Bytes.toUInt(b)) ? keccak256(a, b) : keccak256(b, a);

const merkleRoot = (proof, leaf) =>
  Array.range(MERKLE_DEPTH).reduce(leaf, (acc, k) =>
    (k < proof.len) ? hashPair(acc, proof.nodes[k]) : acc);

// ───────────────────────────── the account ─────────────────────────────

// `inspect` adds views of the account's maps (isNonceUsed, getGrant,
// getApproval, isLive), for tests that compare its state with the
// original's. `main`, the account to deploy, leaves them out: with them it
// is over the EIP-170 size limit.
const account = (inspect) => Reach.App(() => {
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
    ...(inspect ? {
      isNonceUsed: Fun([Bytes(32), UInt], Bool),
      getGrant: Fun([UInt], Grant),
      getApproval: Fun([Bytes(32)], Approval),
      isLive: Fun([UInt], Bool),
    } : {}),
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
  const authenticate = (now, masterKeyId, [grantId, nonce, deadline, opType, structHash], auth) => {
    enforce(now <= deadline, "Expired");
    const pk = obj(auth.publicKey);
    const keyId = keyIdOf(pk);
    const expected = (grantId == 0) ? masterKeyId : grantOf(grantId).keyId;
    enforce(grantId == 0 || expected != ZERO32, "UnknownGrant");
    enforce(keyId == expected, "WrongKey");
    enforce(!isNonceUsed(keyId, nonce), "NonceUsed");
    // The verifier reverts on a bad signature; it returns true otherwise.
    const valid = lms.verifySingleLevel(auth.publicKey, auth.signature, hashTypedData(structHash));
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
    } else if (len >= 4) {
      return leafOf(keccak256(SCOPE_CALL, Bytes.fromAddress(target), BytesDyn.slice(data, 0, 4), ZERO28));
    } else {
      // `BadCalldata`: the caller checks it.
      return ZERO32;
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
        if (inspect) {
          V.isNonceUsed.set((keyId, nonce) => isNonceUsed(keyId, nonce));
          V.getGrant.set((id) => Grant.fromObject(grantOf(id)));
          V.getApproval.set((d) => Approval.fromObject(approvalOf(d)));
          V.isLive.set((id) => isLiveAt(thisViewSecs(), epoch, id));
        }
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
          // One pass over the operation before anything else: the checks the
          // original makes before it authenticates (the ranges its ABI decoder
          // enforces, `MasterOnly`, the nonce list), its header and struct
          // hash, and, for a grant's operation, what it spends of the grant.
          // [grantId, nonce, deadline, opType, structHash, scoped, leaf, value, calldataOk]
          const [grantId, opNonce, deadline, opType, structHash, scoped, leaf, value, calldataOk] = (() => {
            const pre = op;
            switch (pre) {
              case Execute: {
                const r = obj(pre);
                enforce(r.deadline <= U64_MAX, "InvalidParameters");
                const len = BytesDyn.length(r.data);
                return [r.grantId, r.nonce, r.deadline, OP_EXECUTE, structHashOf(op),
                        true, callLeaf(r.target, r.data), r.value, len == 0 || len >= 4];
              }
              case ApproveTyped: {
                const r = obj(pre);
                enforce(r.deadline <= U64_MAX, "InvalidParameters");
                enforce(r.approvalExpiry <= U64_MAX, "InvalidParameters");
                return [r.grantId, r.nonce, r.deadline, OP_APPROVE, structHashOf(op),
                        true, leafOf(keccak256(SCOPE_APPROVE, r.domainSeparator, r.typeHash)), 0, true];
              }
              case Grant: {
                const r = obj(pre);
                enforce(r.deadline <= U64_MAX, "InvalidParameters");
                enforce(r.maxUses <= U32_MAX, "InvalidParameters");
                enforce(r.validAfter <= U64_MAX, "InvalidParameters");
                enforce(r.validUntil <= U64_MAX, "InvalidParameters");
                return [r.grantId, r.nonce, r.deadline, OP_GRANT, structHashOf(op),
                        true, leafOf(keccak256(SCOPE_DELEGATE)), 0, true];
              }
              case Revoke: {
                const r = obj(pre);
                enforce(r.deadline <= U64_MAX, "InvalidParameters");
                return [r.grantId, r.nonce, r.deadline, OP_REVOKE, structHashOf(op), false, ZERO32, 0, true];
              }
              case Rotate: {
                const r = obj(pre);
                enforce(r.grantId == 0, "MasterOnly");
                enforce(r.deadline <= U64_MAX, "InvalidParameters");
                return [r.grantId, r.nonce, r.deadline, OP_ROTATE, structHashOf(op), false, ZERO32, 0, true];
              }
              case Invalidate: {
                const r = obj(pre);
                const len = BytesDyn.length(r.targetNonces);
                enforce(len != 0, "InvalidParameters");
                enforce(len % 32 == 0, "InvalidParameters");
                enforce(len <= 32 * MAX_INVALIDATE, "InvalidParameters");
                enforce(r.deadline <= U64_MAX, "InvalidParameters");
                return [r.grantId, r.nonce, r.deadline, OP_INVALIDATE, structHashOf(op), false, ZERO32, 0, true];
              }
            }
          })();
          // One call site, so the LMS verifier is compiled and verified once.
          const keyId = authenticate(now, masterKeyId, [grantId, opNonce, deadline, opType, structHash], auth);
          // One call site for the grant walk too. Like the original, `BadCalldata`
          // is checked only for a grant's operation, after authentication.
          if (grantId != 0 && scoped) {
            enforce(calldataOk, "BadCalldata");
            authorise(now, epoch, grantId, leaf, value, auth, noI, noG);
          }
          const req = op;
          switch (req) {
            case Execute: {
              const r = obj(req);
              // Take in network tokens sent to the account outside of `submit`.
              const untracked = getUntrackedFunds();
              void untracked;
              // A call the account cannot pay for fails, as a CALL would.
              const [ok, ret] = Contract.rawCall(r.target).pay(r.value)(r.data, r.callGas);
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

export const main = account(false);
export const inspect = account(true);
