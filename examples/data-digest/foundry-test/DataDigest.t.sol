// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.0;

import "../src/index.main.sol";

// Equal values have equal digests, whatever the caller puts in the fields of
// variants that are not in use. `clean` and `deep` make values as the frontend
// does, and `junk` the same values with something else in those fields.
//
// The compiler numbers the types: T0 is Maybe(UInt), T2 Item, T8 Deep,
// T12 the tuple of `plain`, T16 Rec, and T21 the constructor's argument.
contract DataDigestTest {
  uint256 constant E = uint256(keccak256(""));
  ReachContract c;
  function setUp() public { T21 memory a; c = new ReachContract(a); }
  // As the frontend's munge makes them: zero, but the digest of nothing.
  function clean(uint256 k) internal view returns (T2 memory r) {
    r._Seal = E;
    if (k == 0) r.which = _enum_T2.Empty;
    if (k == 1) { r.which = _enum_T2.Potion; r._Potion = 7; }
    if (k == 2) { r.which = _enum_T2.Seal; r._Seal = 8; }
    if (k == 3) { r.which = _enum_T2.Sword; r._Sword._power = 9; r._Sword._by = payable(address(this)); }
  }
  function junk(uint256 k) internal view returns (T2 memory r) {
    r = clean(k); r._Empty = true;
    if (k != 1) r._Potion = 101;
    if (k != 2) r._Seal = 102;
    if (k != 3) { r._Sword._power = 103; r._Sword._by = payable(address(1)); }
  }
  function test_item() public { for (uint256 k = 0; k < 4; k++) {
    uint256 w = uint256(keccak256(abi.encode(clean(k))));
    require(c.Ops_item(clean(k)) == w, "clean"); require(c.Ops_item(junk(k)) == w, "junk"); } }
  function test_same() public { for (uint256 k = 0; k < 4; k++) for (uint256 j = 0; j < 4; j++)
    require(c.Ops_same(clean(k), junk(j)) == (k == j), "same"); }
  function test_payload() public { T2 memory a = clean(1); a._Potion = 8; require(!c.Ops_same(a, clean(1)), "payload"); }
  function test_map() public { for (uint256 k = 0; k < 4; k++) c.Ops_put(clean(k), k + 1);
    for (uint256 k = 0; k < 4; k++) require(c.Ops_get(junk(k)) == k + 1, "map"); }
  // A `Null` is a `bool`, so a caller has two ways to write the only key.
  function test_map_nil() public { c.Ops_putNil(false, 5); require(c.Ops_getNil(false) == 5, "clean"); require(c.Ops_getNil(true) == 5, "junk");
    c.Ops_putNil(true, 6); require(c.Ops_getNil(false) == 6, "one entry"); }
  function test_arr() public { T2[3] memory a = [clean(1), clean(2), clean(3)]; T2[3] memory b = [junk(1), junk(2), junk(3)];
    uint256 w = uint256(keccak256(abi.encode(a))); require(c.Ops_arr(a) == w, "clean"); require(c.Ops_arr(b) == w, "junk"); }
  function test_rec() public { T16 memory a; a.n = 5; a.i = clean(1); T16 memory b; b.n = 5; b.i = junk(1); b.u = true;
    uint256 w = uint256(keccak256(abi.encode(a, uint256(4)))); require(c.Ops_rec(a, 4) == w, "clean"); require(c.Ops_rec(b, 4) == w, "junk"); }
  function test_nil() public { uint256 w = uint256(keccak256(abi.encode(false))); require(c.Ops_nil(false) == w, "clean"); require(c.Ops_nil(true) == w, "junk"); }
  function test_plain() public { T12 memory a; a.elem0 = 3; a.elem1 = payable(address(2)); require(c.Ops_plain(a) == uint256(keccak256(abi.encode(a))), "plain"); }
  function deep(uint256 k) internal view returns (T8 memory r) {
    r._B = [clean(0), clean(0)]; r._C.elem1 = E;
    if (k == 0) { r.which = _enum_T8.A; r._A.which = _enum_T0.Some; r._A._Some = 5; }
    if (k == 1) { r.which = _enum_T8.B; r._B = [clean(3), clean(1)]; }
    if (k == 2) { r.which = _enum_T8.C; r._C.elem0 = true; r._C.elem1 = 77; }
    if (k == 3) { r.which = _enum_T8.D; r._D.elem0 = bytes32(uint256(6)); r._D.elem1 = bytes8(uint64(5)); }
    if (k == 4) r.which = _enum_T8.A;
  }
  function test_deep() public { for (uint256 k = 0; k < 5; k++) {
    T8 memory a = deep(k); T8 memory b = deep(k); uint256 w = uint256(keccak256(abi.encode(a)));
    if (k == 4) b._A._Some = 55; if (k != 0 && k != 4) { b._A.which = _enum_T0.Some; b._A._Some = 9; }
    if (k == 1) b._B = [junk(3), junk(1)]; else b._B = [clean(2), junk(3)];
    if (k != 2) { b._C.elem0 = true; b._C.elem1 = 4; }
    if (k != 3) b._D.elem0 = bytes32(uint256(1));
    require(c.Ops_deep(a) == w, "clean"); require(c.Ops_deep(b) == w, "junk"); } }
}
