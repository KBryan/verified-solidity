// SPDX-License-Identifier: Apache-2.0
pragma solidity 0.8.26;

contract BadAuction {
    address immutable seller = msg.sender;
    uint256 immutable deadline;
    address leader = msg.sender;
    uint256 highest;
    uint256 held;
    bool over;
    //@ uint256 vault;

    constructor(uint256 reserve, uint256 deadline_) {
        (highest, deadline) = (reserve, deadline_);
    }

    function bid() external payable {
        require(!over && block.number < deadline, "closed");
        require(msg.value > highest, "bid more than the highest bid");
        (leader, highest, held) = (msg.sender, msg.value, msg.value);
        //@ vault += msg.value;
        //@ assert(vault == held);
    }

    function close() external {
        require(!over && block.number >= deadline, "not yet");
        over = true;
        uint256 amount = held;
        held = 0;
        //@ vault -= amount;
        payable(seller).transfer(amount);
        //@ assert(vault == held);
    }
}
