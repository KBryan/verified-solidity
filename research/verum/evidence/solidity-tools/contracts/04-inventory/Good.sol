// SPDX-License-Identifier: Apache-2.0
pragma solidity 0.8.26;

contract GoodInventory {
    enum Kind {
        Empty,
        Potion,
        Sword
    }

    struct Item {
        Kind kind;
        uint256 n;
    }

    mapping(address => Item) items;

    function takePotion(uint256 doses) external {
        items[msg.sender] = Item(Kind.Potion, doses);
    }

    function takeSword(uint256 damage) external {
        items[msg.sender] = Item(Kind.Sword, damage);
    }

    function points() external view returns (uint256 result) {
        Item memory item = items[msg.sender];
        if (item.kind == Kind.Potion && item.n > 0) result = 10;
        if (item.kind == Kind.Sword) result = item.n;
        //@ assert(item.kind != Kind.Sword || result == item.n);
    }
}
