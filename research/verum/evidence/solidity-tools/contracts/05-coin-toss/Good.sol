// SPDX-License-Identifier: Apache-2.0
pragma solidity 0.8.26;

contract GoodCoinToss {
    address immutable alice = msg.sender;
    uint256 immutable stake = msg.value;
    uint256 immutable playBy;
    uint256 immutable openBy;
    bytes32 immutable commitment;
    bool guess;
    address bob;
    bool over;

    constructor(bytes32 commitment_, uint256 playBy_, uint256 openBy_) payable {
        require(msg.value <= type(uint256).max / 2, "stake too large");
        require(playBy_ < openBy_, "time to open");
        commitment = commitment_;
        openBy = openBy_;
        playBy = playBy_;
    }

    function play(bool guess_) external payable {
        require(!over && bob == address(0) && block.number < playBy, "too late to play");
        require(msg.value == stake, "pay the stake");
        bob = msg.sender;
        guess = guess_;
    }

    function open(uint256 salt, bool heads) external {
        require(!over && bob != address(0) && block.number < openBy, "too late to open");
        require(msg.sender == alice, "only Alice");
        require(keccak256(abi.encode(salt, heads)) == commitment, "not what was committed");
        over = true;
        payable(guess == heads ? bob : alice).transfer(2 * stake);
    }

    function noOpen() external {
        require(!over && bob != address(0) && block.number >= openBy, "Alice may still open");
        over = true;
        payable(bob).transfer(2 * stake);
    }

    function noPlay() external {
        require(!over && bob == address(0) && block.number >= playBy, "Bob may still play");
        over = true;
        payable(alice).transfer(stake);
    }
}
