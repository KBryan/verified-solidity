// SPDX-License-Identifier: Apache-2.0
pragma solidity 0.8.26;

contract GoodMultisig {
    address immutable a;
    address immutable b;
    address immutable c;
    uint256 funds;
    address by;
    uint256 public count;
    address payee;
    uint256 amount;

    constructor(address a_, address b_, address c_) {
        require(a_ != b_ && b_ != c_ && a_ != c_, "three different owners");
        (a, b, c) = (a_, b_, c_);
    }

    function isOwner(address who) internal view returns (bool) {
        return who == a || who == b || who == c;
    }

    function deposit() external payable returns (uint256) {
        funds += msg.value;
        return funds;
    }

    function propose(address payee_, uint256 amount_) external returns (uint256) {
        require(isOwner(msg.sender), "only an owner");
        (by, payee, amount) = (msg.sender, payee_, amount_);
        return ++count;
    }

    function approve(uint256 id, address to, uint256 value) external returns (uint256) {
        require(isOwner(msg.sender), "only an owner");
        require(by != address(0), "nothing is proposed");
        require(msg.sender != by, "a different owner approves");
        require(id == count && to == payee && value == amount, "another payment");
        require(value <= funds, "not enough funds");
        //@ assert(isOwner(msg.sender) && msg.sender != by);
        funds -= value;
        by = address(0);
        payable(to).transfer(value);
        return funds;
    }
}
