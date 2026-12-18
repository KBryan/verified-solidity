'reach 0.1';

// LMS (RFC 8554), single level, SHA-256, M = N = 32: the part of the original
// LmsVerifier that PQAuthorityAccount uses. Shared by verifier.rsh, which
// deploys it as its own contract, and index.rsh, which uses its types.

// RFC 8554 domain-separation constants (section 7.1).
const D_PBLC = Bytes.fromHex('0x8080');
const D_MESG = Bytes.fromHex('0x8181');
const D_LEAF = Bytes.fromHex('0x8282');
const D_INTR = Bytes.fromHex('0x8383');

// An HSS public key with L = 1: u32 L || u32 lmsType || u32 otsType || I || T1.
export const PubKey = Struct([
  ['levels', UInt],
  ['lmsType', UInt],
  ['otsType', UInt],
  ['I', Bytes(16)],
  ['T1', Bytes(32)],
]);

// An HSS signature with L = 1: u32 (L - 1), then one LMS signature:
// u32 q || u32 otsType || C || y[0..p) || u32 lmsType || path[0..h).
// `y` is the p 32-byte chain values, `path` the h 32-byte siblings.
export const Sig = Struct([
  ['levels', UInt],
  ['q', UInt],
  ['otsType', UInt],
  ['C', Bytes(32)],
  ['y', BytesDyn],
  ['lmsType', UInt],
  ['path', BytesDyn],
]);

// The low 32 bits, as abi.encodePacked(uint32(x)).
export const u32 = (x) => Bytes.fromUInt(x % 4294967296, 4);
const obj = (x) => Struct.toObject(x);

// ───────────────────────────── LMS (RFC 8554) ─────────────────────────────

// Algorithm 4b: the candidate LM-OTS public key Kc, for Winternitz width w
// (bits per digit), p chains and checksum left shift ls, all known at compile
// time. Q is the message digest; y holds the p chain values.
const otsCandidate = (w, p, ls) => (I, qb, Q, y) => {
  // lmsVerify enforces this before choosing p; stating it here, where p is
  // known, lets the verifier settle every slice of y below without a solver.
  // An assertion is only checked statically, so this adds no runtime code.
  assert(BytesDyn.length(y) == 32 * p);
  const n = 256 / w; // digits of Q; the other p - n come from the checksum
  const mask = (1 << w) - 1;
  const Qn = Bytes.toUInt(Q);
  // coef(Q, i, w): digits are read most-significant first.
  const qDigit = (i) => UInt((Qn >> UInt256(256 - w * (i + 1))) & UInt256(mask));
  // Section 4.4: the checksum, shifted left by ls, fills 16 bits. The sum is
  // at most n * mask <= 8160, so `acc % 65536` is `acc`; it tells the compiler
  // that the sum cannot overflow, which it then needs no solver to prove.
  const cksm = UInt256(Array.range(n).reduce(0, (acc, i) => (acc % 65536) + (mask - qDigit(i))) * (1 << ls));
  const cDigit = (k) => UInt((cksm >> UInt256(16 - w * (k + 1))) & UInt256(mask));
  const js = Array.range(mask);
  // Finish chain i from step a: tmp = H(I || u32 q || u16 i || u8 j || tmp) for j in [a, mask).
  const chain = (i, a) =>
    js.reduce(BytesDyn.slice(y, 32 * i, 32), (tmp, j) =>
      (j >= a) ? sha256(I, qb, Bytes.fromUInt(i, 2), Bytes.fromUInt(j, 1), tmp) : tmp);
  const zq = Array.range(n).map((i) => chain(i, qDigit(i)));
  const zc = Array.range(p - n).map((k) => chain(n + k, cDigit(k)));
  return sha256(I, qb, D_PBLC, zq, zc);
};

// LmsVerifier.verifySingleLevel: reverts unless sig is a valid signature of
// digest under pk, with leaf index sig.q.
export const lmsVerify = (pk, sigS, message) => {
  const sig = obj(sigS);
  enforce(pk.levels == 1, "BadSignature");
  enforce(sig.levels == 0, "BadSignature");
  const lmsT = pk.lmsType;
  const otsT = pk.otsType;
  enforce(lmsT >= 5, "BadSignature");
  enforce(lmsT <= 9, "BadSignature");
  enforce(otsT >= 1, "BadSignature");
  enforce(otsT <= 4, "BadSignature");
  enforce(sig.otsType == otsT, "BadSignature");
  enforce(sig.lmsType == lmsT, "BadSignature");
  const h = 5 * (lmsT - 4);
  const twoH = (lmsT == 5) ? 32 : (lmsT == 6) ? 1024 : (lmsT == 7) ? 32768 : (lmsT == 8) ? 1048576 : 33554432;
  const p = (otsT == 1) ? 265 : (otsT == 2) ? 133 : (otsT == 3) ? 67 : 34;
  enforce(sig.q < twoH, "BadSignature");
  enforce(BytesDyn.length(sig.y) == 32 * p, "BadSignature");
  enforce(BytesDyn.length(sig.path) == 32 * h, "BadSignature");
  const I = pk.I;
  const qb = u32(sig.q);
  const Q = sha256(I, qb, D_MESG, sig.C, message);
  const kc = (() => {
    if (otsT == 4) {
      return otsCandidate(8, 34, 0)(I, qb, Q, sig.y);
    } else if (otsT == 3) {
      return otsCandidate(4, 67, 4)(I, qb, Q, sig.y);
    } else if (otsT == 2) {
      return otsCandidate(2, 133, 6)(I, qb, Q, sig.y);
    } else {
      return otsCandidate(1, 265, 7)(I, qb, Q, sig.y);
    }
  })();
  // Algorithm 6a step 4: climb the tree from leaf node 2^h + q.
  const node0 = twoH + sig.q;
  const leaf = sha256(I, u32(node0), D_LEAF, kc);
  const [root, top] = Array.range(25).reduce([leaf, node0], ([tmp, node], k) => {
    if (k < h) {
      const sibling = BytesDyn.slice(sig.path, 32 * k, 32);
      const parent = node / 2;
      const pb = Bytes.fromUInt(parent, 4);
      const next = (node % 2 == 1)
        ? sha256(I, pb, D_INTR, sibling, tmp)
        : sha256(I, pb, D_INTR, tmp, sibling);
      return [next, parent];
    } else {
      return [tmp, node];
    }
  });
  void top;
  enforce(root == pk.T1, "BadSignature");
};
