// SPDX-License-Identifier: Apache-2.0
pragma solidity 0.8.26;

contract GoodShop {
    address immutable merchant = msg.sender;
    uint256 immutable price;
    uint256 public left;

    constructor(uint256 price_, uint256 stock_) {
        (price, left) = (price_, stock_);
    }

    function buy(uint256 quantity) external payable returns (uint256) {
        require(left > 0, "sold out");
        require(quantity <= left, "not enough stock");
        require(msg.value == price, "pay the price");
        //@ assert(quantity <= left);
        left -= quantity;
        payable(merchant).transfer(msg.value);
        return left;
    }
}
