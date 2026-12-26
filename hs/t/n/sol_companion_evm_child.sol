// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.0;

contract Child {
  function f() external pure {
    // Not in the EVM version that reachc compiles for
    assembly { mcopy(0, 32, 32) }
  }
}
