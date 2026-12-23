// SPDX-License-Identifier: Apache-2.0
pragma solidity 0.8.26;

contract BadCoinToss {
    address immutable alice = msg.sender;
    uint256 immutable stake = msg.value;
    uint256 immutable playBy;
    bool private heads;
    address bob;
    bool over;

    constructor(bool heads_, uint256 playBy_) payable {
        require(msg.value <= type(uint256).max / 2, "stake too large");
        heads = heads_;
        playBy = playBy_;
    }

    function play(bool guess) external payable {
        require(!over && bob == address(0) && block.number < playBy, "too late to play");
        require(msg.value == stake, "pay the stake");
        bob = msg.sender;
        over = true;
        payable(guess == heads ? bob : alice).transfer(2 * stake);
    }

    function noPlay() external {
        require(!over && bob == address(0) && block.number >= playBy, "Bob may still play");
        over = true;
        payable(alice).transfer(stake);
    }
}
