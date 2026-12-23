// SPDX-License-Identifier: Apache-2.0
pragma solidity 0.8.26;

contract GoodEscrow {
    address immutable buyer = msg.sender;
    address immutable seller;
    uint256 immutable amount = msg.value;
    uint256 immutable deadline;
    bool public over;
    //@ uint256 held;

    constructor(address seller_, uint256 deadline_) payable {
        (seller, deadline) = (seller_, deadline_);
        //@ held = msg.value;
    }

    function decide(bool approved) external {
        require(!over && block.number < deadline && msg.sender == buyer, "only the buyer, in time");
        over = true;
        //@ held -= amount;
        payable(approved ? seller : buyer).transfer(amount);
        //@ assert(held == 0);
    }

    function expire() external {
        require(!over && block.number >= deadline, "not yet");
        over = true;
        //@ held -= amount;
        payable(buyer).transfer(amount);
        //@ assert(held == 0);
    }
}
