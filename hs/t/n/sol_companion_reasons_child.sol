// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.0;

// Too many variables without the IR, and the assembly keeps the IR from moving
// them to memory
contract Child {
  function f(uint x) external pure returns (uint r) {
    uint b0 = x * 3;
    uint b1 = x * 4;
    uint b2 = x * 5;
    uint b3 = x * 6;
    uint b4 = x * 7;
    uint b5 = x * 8;
    uint b6 = x * 9;
    uint b7 = x * 10;
    uint b8 = x * 11;
    uint b9 = x * 12;
    uint b10 = x * 13;
    uint b11 = x * 14;
    uint b12 = x * 15;
    uint b13 = x * 16;
    uint b14 = x * 17;
    uint b15 = x * 18;
    uint b16 = x * 19;
    assembly { mstore(0, x) }
    r ^= b0 / (r + 1);
    r ^= b1 / (r + 1);
    r ^= b2 / (r + 1);
    r ^= b3 / (r + 1);
    r ^= b4 / (r + 1);
    r ^= b5 / (r + 1);
    r ^= b6 / (r + 1);
    r ^= b7 / (r + 1);
    r ^= b8 / (r + 1);
    r ^= b9 / (r + 1);
    r ^= b10 / (r + 1);
    r ^= b11 / (r + 1);
    r ^= b12 / (r + 1);
    r ^= b13 / (r + 1);
    r ^= b14 / (r + 1);
    r ^= b15 / (r + 1);
    r ^= b16 / (r + 1);
    r ^= b0 / (r + 2);
    r ^= b1 / (r + 2);
    r ^= b2 / (r + 2);
    r ^= b3 / (r + 2);
    r ^= b4 / (r + 2);
    r ^= b5 / (r + 2);
    r ^= b6 / (r + 2);
    r ^= b7 / (r + 2);
    r ^= b8 / (r + 2);
    r ^= b9 / (r + 2);
    r ^= b10 / (r + 2);
    r ^= b11 / (r + 2);
    r ^= b12 / (r + 2);
    r ^= b13 / (r + 2);
    r ^= b14 / (r + 2);
    r ^= b15 / (r + 2);
    r ^= b16 / (r + 2);
  }
}
