// SPDX-License-Identifier: Apache-2.0
pragma solidity 0.8.26;

contract GoodRps {
    address immutable alice = msg.sender;
    uint256 immutable stake = msg.value;
    uint256 immutable playBy;
    uint256 immutable openBy;
    bytes32 immutable commitment;
    address bob;
    uint256 hand;
    bool played;
    bool over;
    //@ uint256 held;

    constructor(bytes32 commitment_, uint256 playBy_, uint256 openBy_) payable {
        require(msg.value <= type(uint256).max / 2, "stake too large");
        require(playBy_ < openBy_, "time to open");
        (commitment, playBy, openBy) = (commitment_, playBy_, openBy_);
        //@ held = msg.value;
    }

    function pay(address to, uint256 amount) internal {
        //@ held -= amount;
        payable(to).transfer(amount);
    }

    function play(uint256 hand_) external payable {
        require(hand_ < 3, "not a hand");
        require(!over && !played && block.number < playBy, "too late to play");
        require(msg.value == stake, "pay the stake");
        bob = msg.sender;
        played = true;
        hand = hand_;
        //@ held += msg.value;
    }

    function open(uint256 salt, uint256 a) external {
        require(!over && played && block.number < openBy, "too late to open");
        require(msg.sender == alice, "only Alice");
        require(a < 3, "not a hand");
        require(keccak256(abi.encode(salt, a)) == commitment, "not what was committed");
        over = true;
        if (a == hand) {
            pay(alice, stake);
            pay(bob, stake);
        } else {
            pay(a == (hand + 1) % 3 ? alice : bob, 2 * stake);
        }
        //@ assert(held == 0);
    }

    function noPlay() external {
        require(!over && !played && block.number >= playBy, "Bob may still play");
        over = true;
        pay(alice, stake);
        //@ assert(held == 0);
    }

    function noOpen() external {
        require(!over && played && block.number >= openBy, "Alice may still open");
        over = true;
        pay(bob, 2 * stake);
        //@ assert(held == 0);
    }
}
