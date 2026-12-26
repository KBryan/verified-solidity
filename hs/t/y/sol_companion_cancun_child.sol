// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.0;

contract Child {
  // `mcopy` needs Cancun
  function echo(uint256 x) external pure returns (uint256 y) {
    assembly {
      let p := mload(0x40)
      mstore(p, x)
      mcopy(add(p, 32), p, 32)
      y := mload(add(p, 32))
    }
  }

  function half(uint256 x) external pure returns (uint256 y) {
    y = x / 2;
    assert(y <= x);
  }
}
