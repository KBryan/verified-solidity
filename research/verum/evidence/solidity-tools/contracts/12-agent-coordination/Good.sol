// SPDX-License-Identifier: Apache-2.0
pragma solidity 0.8.26;

contract GoodCoordination {
    address immutable proposer = msg.sender;
    address immutable first;
    address immutable second;
    uint256 immutable share;
    uint256 immutable deadline;
    bool one;
    bool two;
    bool over;

    constructor(address first_, address second_, uint256 share_, uint256 deadline_) payable {
        require(first_ != second_, "two different workers");
        require(msg.value == 2 * share_, "pay both shares");
        (first, second, share, deadline) = (first_, second_, share_, deadline_);
    }

    function accept() external returns (bool) {
        require(!over && block.number < deadline, "closed");
        require(msg.sender == first || msg.sender == second, "only a named worker");
        if (msg.sender == first) one = true;
        else two = true;
        return one && two;
    }

    function execute() external {
        require(!over && block.number < deadline, "closed");
        require(one && two, "both workers must accept first");
        //@ assert(one && two);
        over = true;
        payable(first).transfer(share);
        payable(second).transfer(share);
    }

    function cancel() external {
        require(!over && block.number < deadline, "closed");
        require(msg.sender == proposer && !(one && two), "only the proposer, before both accept");
        over = true;
        payable(proposer).transfer(2 * share);
    }

    function expire() external {
        require(!over && block.number >= deadline, "not yet");
        over = true;
        payable(proposer).transfer(2 * share);
    }
}
