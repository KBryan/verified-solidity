#!/usr/bin/env python3
"""RFC 8554 LMS signer (single-level HSS, SHA-256, N = M = 32) for the tests.

Keys are derived from a seed. Only the first REAL_LEAVES leaves have one-time
keys; every subtree without one gets a pseudo-random node value, so that the
tree of any height (up to H25) has a root, and every real leaf an
authentication path, without hashing 2^h leaves. A verifier cannot tell the
difference: it only follows one path.

Usage (output is hex, for Foundry's ffi cheatcode):
  lms.py pub  OTS LMS SEED           -> the 60-byte HSS public key
  lms.py sign OTS LMS SEED Q MSG     -> abi.encode(bytes pub, bytes sig)
OTS is the LM-OTS type code (1-4), LMS the LMS type code (5-9), SEED and MSG
hex strings, Q the leaf index.
"""

import hashlib
import sys

REAL_LEAVES = 8

D_PBLC = b"\x80\x80"
D_MESG = b"\x81\x81"
D_LEAF = b"\x82\x82"
D_INTR = b"\x83\x83"

# RFC 8554 Table 1: type -> (w, p, ls)
OTS = {1: (1, 265, 7), 2: (2, 133, 6), 3: (4, 67, 4), 4: (8, 34, 0)}


def H(*parts):
    return hashlib.sha256(b"".join(parts)).digest()


def u8(x):
    return x.to_bytes(1, "big")


def u16(x):
    return x.to_bytes(2, "big")


def u32(x):
    return x.to_bytes(4, "big")


def coef(s, i, w):
    return ((1 << w) - 1) & (s[(i * w) // 8] >> (8 - (w * (i % (8 // w)) + w)))


def cksm(s, w, ls):
    total = 0
    for i in range(256 // w):
        total += (1 << w) - 1 - coef(s, i, w)
    return u16(total << ls)


class Key:
    def __init__(self, ots, lms, seed):
        self.ots, self.lms, self.seed = ots, lms, seed
        self.w, self.p, self.ls = OTS[ots]
        self.h = 5 * (lms - 4)
        self.I = H(b"I", seed)[:16]
        self.nodes = {}

    def x(self, q, i):
        return H(b"x", self.seed, u32(q), u16(i))

    def ots_pub(self, q):
        ys = []
        for i in range(self.p):
            tmp = self.x(q, i)
            for j in range((1 << self.w) - 1):
                tmp = H(self.I, u32(q), u16(i), u8(j), tmp)
            ys.append(tmp)
        return H(self.I, u32(q), D_PBLC, *ys)

    def has_real(self, r):
        # Leaves under node r are [r << d, (r + 1) << d) for depth d below it.
        d = 0
        while (r << d) < (1 << self.h):
            d += 1
        lo = (r << d) - (1 << self.h)
        return lo < REAL_LEAVES

    def node(self, r):
        if r in self.nodes:
            return self.nodes[r]
        if not self.has_real(r):
            v = H(b"fake", self.seed, u32(r))
        elif r >= (1 << self.h):
            v = H(self.I, u32(r), D_LEAF, self.ots_pub(r - (1 << self.h)))
        else:
            v = H(self.I, u32(r), D_INTR, self.node(2 * r), self.node(2 * r + 1))
        self.nodes[r] = v
        return v

    def pub(self):
        return u32(1) + u32(self.lms) + u32(self.ots) + self.I + self.node(1)

    def sign(self, q, msg):
        assert q < REAL_LEAVES and q < (1 << self.h)
        C = H(b"C", self.seed, u32(q), msg)
        Q = H(self.I, u32(q), D_MESG, C, msg)
        digits = Q + cksm(Q, self.w, self.ls)
        ys = []
        for i in range(self.p):
            tmp = self.x(q, i)
            for j in range(coef(digits, i, self.w)):
                tmp = H(self.I, u32(q), u16(i), u8(j), tmp)
            ys.append(tmp)
        path = []
        r = (1 << self.h) + q
        while r > 1:
            path.append(self.node(r ^ 1))
            r //= 2
        lms_sig = u32(q) + u32(self.ots) + C + b"".join(ys) + u32(self.lms) + b"".join(path)
        return u32(0) + lms_sig


def abi_bytes_pair(a, b):
    def enc(x):
        pad = (32 - len(x) % 32) % 32
        return len(x).to_bytes(32, "big") + x + b"\x00" * pad

    ea = enc(a)
    return (64).to_bytes(32, "big") + (64 + len(ea)).to_bytes(32, "big") + ea + enc(b)


def unhex(s):
    return bytes.fromhex(s[2:] if s.startswith("0x") else s)


def main(argv):
    cmd, ots, lms, seed = argv[1], int(argv[2]), int(argv[3]), unhex(argv[4])
    key = Key(ots, lms, seed)
    if cmd == "pub":
        out = key.pub()
    elif cmd == "sign":
        out = abi_bytes_pair(key.pub(), key.sign(int(argv[5]), unhex(argv[6])))
    else:
        raise SystemExit(__doc__)
    sys.stdout.write("0x" + out.hex())


if __name__ == "__main__":
    main(sys.argv)
