'reach 0.1';

// Exercises the `sha256`, `keccak256`, `Bytes.fromUInt`, `Bytes.toUInt`, `Bytes.fromAddress`,
// `BytesDyn.length`/`slice`, `Array.range`, `thisViewSecs` and `Contract.rawCall` primitives.
// Compile with `reach sol`; foundry-test/ runs the emitted contract.
//
// `call` and `send` forward their payment to the target with exactly `gas` gas.
// Whatever is left over (all of it, if the call failed) goes back to the caller,
// so the contract never holds a balance between calls.
// The deployer names a token, which the contract therefore tracks: a raw call
// may not target it.

export const main = Reach.App(() => {
  setOptions({ connectors: [ETH] });

  const Deployer = Participant('Deployer', {
    tok: Token,
    ready: Fun([], Null),
  });
  const P = API({
    hashDyn: Fun([BytesDyn], Bytes(32)),
    hash4: Fun([Bytes(4)], Bytes(32)),
    hash64: Fun([Bytes(64)], Bytes(32)),
    keccakDyn: Fun([BytesDyn], Bytes(32)),
    keccak64: Fun([Bytes(64)], Bytes(32)),
    eip712: Fun([Bytes(32), Bytes(32)], Bytes(32)),
    hashMany: Fun([BytesDyn, Bytes(4), Bytes(64)], Bytes(32)),
    u32: Fun([UInt], Bytes(4)),
    u256: Fun([UInt], Bytes(32)),
    lmsLeaf: Fun([Bytes(16), UInt, Bytes(32)], Bytes(32)),
    toUInt4: Fun([Bytes(4)], UInt256),
    toUInt32: Fun([Bytes(32)], UInt256),
    fromAddr: Fun([Address], Bytes(32)),
    dynLen: Fun([BytesDyn], UInt),
    selector: Fun([BytesDyn], Bytes(4)),
    sliceAt: Fun([BytesDyn, UInt], Bytes(2)),
    hashArr: Fun([Array(Bytes(32), 3)], Bytes(32)),
    countBelow: Fun([UInt], UInt),
    call: Fun([Contract, BytesDyn, UInt, UInt], Tuple(Bool, BytesDyn)),
    send: Fun([Address, UInt], Bool),
  });

  const V = View({ viewSecs: Fun([], UInt) });
  init();

  Deployer.only(() => {
    const tok = declassify(interact.tok);
    interact.ready();
  });
  Deployer.publish(tok);

  V.viewSecs.set(() => thisViewSecs());
  const done = parallelReduce(false)
    .invariant(balance() == 0 && balance(tok) == 0)
    .while(!done)
    .api_(P.hashDyn, (b) => {
      return [(k) => {
        k(sha256(b));
        return false;
      }];
    })
    .api_(P.hash4, (b) => {
      return [(k) => {
        k(sha256(b));
        return false;
      }];
    })
    .api_(P.hash64, (b) => {
      return [(k) => {
        k(sha256(b));
        return false;
      }];
    })
    .api_(P.keccakDyn, (b) => {
      return [(k) => {
        k(keccak256(b));
        return false;
      }];
    })
    .api_(P.keccak64, (b) => {
      return [(k) => {
        k(keccak256(b));
        return false;
      }];
    })
    // An EIP-712 digest: keccak256(0x1901 || domainSeparator || structHash).
    .api_(P.eip712, (domain, struct) => {
      return [(k) => {
        k(keccak256(Bytes.fromHex('0x1901'), domain, struct));
        return false;
      }];
    })
    // Several arguments are hashed as their concatenation.
    .api_(P.hashMany, (a, b, c) => {
      return [(k) => {
        k(sha256(a, b, c));
        return false;
      }];
    })
    // A UInt fits in 4 bytes only below 2^32; the check lets the verifier prove it.
    .api_(P.u32, (x) => {
      check(x < 4294967296, "does not fit in 4 bytes");
      return [(k) => {
        k(Bytes.fromUInt(x, 4));
        return false;
      }];
    })
    // Any UInt fits in 32 bytes, so no check is needed.
    .api_(P.u256, (x) => {
      return [(k) => {
        k(Bytes.fromUInt(x, 32));
        return false;
      }];
    })
    // An LMS leaf hash (RFC 8554): H(I || u32str(r) || u16str(D_LEAF) || K).
    .api_(P.lmsLeaf, (I, r, K) => {
      check(r < 4294967296, "r does not fit in 4 bytes");
      return [(k) => {
        k(sha256(I, Bytes.fromUInt(r, 4), Bytes.fromUInt(0x8282, 2), K));
        return false;
      }];
    })
    .api_(P.toUInt4, (b) => {
      return [(k) => {
        k(Bytes.toUInt(b));
        return false;
      }];
    })
    .api_(P.toUInt32, (b) => {
      return [(k) => {
        k(Bytes.toUInt(b));
        return false;
      }];
    })
    .api_(P.fromAddr, (a) => {
      return [(k) => {
        k(Bytes.fromAddress(a));
        return false;
      }];
    })
    .api_(P.dynLen, (d) => {
      return [(k) => {
        k(BytesDyn.length(d));
        return false;
      }];
    })
    // A call's selector: its first 4 bytes, once its length is checked.
    .api_(P.selector, (d) => {
      check(BytesDyn.length(d) >= 4, "calldata shorter than a selector");
      return [(k) => {
        k(BytesDyn.slice(d, 0, 4));
        return false;
      }];
    })
    .api_(P.sliceAt, (d, start) => {
      // Separate checks: `&&` evaluates both sides, so `start + 2` needs the first.
      check(start <= UInt.max - 2, "start too large");
      check(start + 2 <= BytesDyn.length(d), "out of bounds");
      return [(k) => {
        k(BytesDyn.slice(d, start, 2));
        return false;
      }];
    })
    .api_(P.hashArr, (zs) => {
      return [(k) => {
        k(sha256(Bytes.fromHex('0x8080'), zs));
        return false;
      }];
    })
    // Array.range compiles to a loop rather than 40 copies of its body.
    .api_(P.countBelow, (x) => {
      return [(k) => {
        k(Array.range(40).reduce(0, (acc, i) => (i < x) ? acc + 1 : acc));
        return false;
      }];
    })
    .api_(P.call, (target, data, gas, value) => {
      return [value, (k) => {
        const [ok, ret] = Contract.rawCall(target).pay(value)(data, gas);
        transfer(balance()).to(this);
        k([ok, ret]);
        return false;
      }];
    })
    // A raw call can target an `Address`, such as an account with no code.
    .api_(P.send, (to, value) => {
      return [value, (k) => {
        const [ok, _] = Contract.rawCall(to).pay(value)(BytesDyn(''), 0);
        transfer(balance()).to(this);
        k(ok);
        return false;
      }];
    });

  commit();
  exit();
});
