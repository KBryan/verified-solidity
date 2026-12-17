'reach 0.1';

// The operations of the account (index.rsh) and their encodings: key IDs and
// EIP-712 struct hashes, domain separators and digests. The account uses them
// to check signatures, and the verifier (verifier.rsh) offers them as views,
// so that the account need not carry them as views of its own.

import { u32 } from './lms.rsh';

// keccak256 constants from the original (see foundry-test for the check that they match).
const EXECUTE_TYPEHASH = Bytes.fromHex('0x4a171d70259259f92d14151e9bf2dcf1050e141f56ff3b426205b7eec65abe3e');
const APPROVE_TYPEHASH = Bytes.fromHex('0x22d7e201e0cfdf7772e65b7ffe7db43ac99ffe5f284687439609093c2493f067');
const GRANT_TYPEHASH = Bytes.fromHex('0xd6d3f03291491979ded9e1be1b510f23beae8b4f7a3fba71d0dfadcd74123845');
const REVOKE_TYPEHASH = Bytes.fromHex('0x4da29af8f17ab5a9ef2e61ba62675e50eb9657094c32de9ffdaea46e01df3268');
const ROTATE_TYPEHASH = Bytes.fromHex('0xf9515b7bbaf2faebe29cdf2c93c413731e55aac204f6a5bd185ee719316b2d89');
const INVALIDATE_TYPEHASH = Bytes.fromHex('0xf26300c3c3e49543a6d3cda0c4e0f3ce68e29a1d70fa690198ba99000dd0a836');
const DOMAIN_TYPEHASH = Bytes.fromHex('0x8b73c3c69bb8fe3d512ecc4cf759cc79239f7b179b0ffacaa9a75d522b39400f');
const NAME_HASH = Bytes.fromHex('0x1e315a5bcfad6ec7257a425baa73570b845bc86fc59f65c0267e5eb771e8f0ea'); // "PQAA"
const VERSION_HASH = Bytes.fromHex('0xc89efdaa54c0f20c7adf612882df0950f5a951637e0307cdcb4c672f298b8bc6'); // "1"

const ALG_LMS_SHA256 = Bytes.fromHex('0x01');
export const EIP191_PREFIX = Bytes.fromHex('0x1901');

// The types of the ABI are Structs, whose field order is the one given here.
// The code reads them as objects, via Struct.toObject.

export const ExecuteReq = Struct([
  ['grantId', UInt],
  ['nonce', UInt],
  ['target', Address],
  ['value', UInt],
  ['data', BytesDyn],
  ['callGas', UInt],
  ['deadline', UInt],
]);

export const ApproveReq = Struct([
  ['grantId', UInt],
  ['nonce', UInt],
  ['domainSeparator', Bytes(32)],
  ['typeHash', Bytes(32)],
  ['encodedData', BytesDyn],
  ['approvalExpiry', UInt],
  ['deadline', UInt],
]);

export const GrantReq = Struct([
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

export const RevokeReq = Struct([
  ['grantId', UInt],
  ['nonce', UInt],
  ['targetGrantId', UInt],
  ['deadline', UInt],
]);

export const RotateReq = Struct([
  ['grantId', UInt],
  ['nonce', UInt],
  ['newKeyId', Bytes(32)],
  ['deadline', UInt],
]);

// targetNonces: the nonces as packed 32-byte big-endian words.
export const InvalidateReq = Struct([
  ['grantId', UInt],
  ['nonce', UInt],
  ['targetNonces', BytesDyn],
  ['deadline', UInt],
]);

export const Op = Data({
  Execute: ExecuteReq,
  ApproveTyped: ApproveReq,
  Grant: GrantReq,
  Revoke: RevokeReq,
  Rotate: RotateReq,
  Invalidate: InvalidateReq,
});

export const obj = (x) => Struct.toObject(x);

export const u256 = (x) => Bytes.fromUInt(x, 32);

export const keyIdOf = (pk) =>
  keccak256(ALG_LMS_SHA256, u32(pk.levels), u32(pk.lmsType), u32(pk.otsType), pk.I, pk.T1);

export const structHashOf = (op) => {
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

// The EIP-712 domain separator, and the digest of a struct hash, of the
// account at `account` on this chain.
export const domainSeparatorOf = (account) =>
  keccak256(DOMAIN_TYPEHASH, NAME_HASH, VERSION_HASH, u256(getChainId()), Bytes.fromAddress(account));

export const hashTypedDataOf = (account, structHash) =>
  keccak256(EIP191_PREFIX, domainSeparatorOf(account), structHash);
