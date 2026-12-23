// SPDX-License-Identifier: Apache-2.0
pragma solidity 0.8.26;

contract GoodHealth {
    uint256 public hp = 100;

    function hit(uint256 n) external returns (uint256) {
        hp = n >= hp ? 0 : hp - n;
        //@ assert(hp <= 100);
        return hp;
    }

    function drink(uint256 n) external returns (uint256) {
        require(n <= 50, "a potion heals at most 50");
        hp = hp + n > 100 ? 100 : hp + n;
        //@ assert(hp <= 100);
        return hp;
    }
}
