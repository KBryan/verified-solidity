// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.26;

// Ordinary Solidity versions of the playground contracts, written by hand from
// research/verum/evaluation/requirements.md and not from the generated code.
// Differential.t.sol compares them with the generated contracts, and
// Benchmark.t.sol measures both. They are test fixtures, not examples to copy.
//
// Where a requirement and the program disagree, the reference follows the
// program and names the finding (F1...) in research/verum/evaluation.

contract RefHello {
    bool waved;

    function greeting() external view returns (bytes12) {
        require(!waved, "over");
        return "Hello, Verum";
    }

    function wave() external returns (uint256) {
        require(!waved, "over");
        waved = true;
        return 42;
    }
}

contract RefCalculator {
    function average(uint256 a, uint256 b) external pure returns (uint256) {
        (uint256 low, uint256 high) = a < b ? (a, b) : (b, a);
        return low + (high - low) / 2;
    }

    function divide(uint256 a, uint256 b) external pure returns (uint256) {
        require(b > 0, "division by zero");
        return a / b;
    }
}

contract RefHealth {
    uint256 hp = 100;

    function hit(uint256 n) external returns (uint256) {
        hp = n >= hp ? 0 : hp - n;
        return hp;
    }

    function drink(uint256 n) external returns (uint256) {
        hp = n >= 100 - hp ? 100 : hp + n;
        return hp;
    }
}

contract RefInventory {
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

    function use() external returns (uint256) {
        Item storage item = items[msg.sender];
        if (item.kind == Kind.Empty) return 0;
        if (item.kind == Kind.Sword) return item.n;
        if (item.n == 0) return 0;
        item.n--;
        return 10;
    }
}

// Levels 05 and 06: commit, play in the clear, open.
abstract contract RefCommitted {
    address immutable alice;
    uint256 immutable commitment;
    uint256 immutable stake;
    uint256 immutable playBy;
    uint256 immutable openBy;
    address bob;
    bool over;

    constructor(uint256 commitment_, uint256 stake_, uint256 playBy_, uint256 openBy_) payable {
        require(stake_ <= type(uint256).max / 2, "stake too large");
        require(msg.value == stake_, "pay the stake");
        require(playBy_ < openBy_, "time to open");
        (alice, commitment, stake, playBy, openBy) = (msg.sender, commitment_, stake_, playBy_, openBy_);
    }

    function joining() internal {
        require(!over && bob == address(0) && block.number < playBy, "too late to play");
        require(msg.value == stake, "pay the stake");
        bob = msg.sender;
    }

    function opening() internal {
        require(!over && bob != address(0) && block.number < openBy, "too late to open");
        require(msg.sender == alice, "only Alice");
        over = true;
    }

    function noPlay() external {
        require(!over && bob == address(0) && block.number >= playBy, "Bob may still play");
        over = true;
        payable(alice).transfer(stake);
    }

    function noOpen() external {
        require(!over && bob != address(0) && block.number >= openBy, "Alice may still open");
        // F2: a timeout can be triggered by the program's participants only.
        require(msg.sender == alice || msg.sender == bob, "only a player");
        over = true;
        payable(bob).transfer(2 * stake);
    }
}

contract RefCoinToss is RefCommitted {
    bool guess;

    constructor(uint256 c, uint256 s, uint256 p, uint256 o) payable RefCommitted(c, s, p, o) {}

    function play(bool guess_) external payable {
        joining();
        guess = guess_;
    }

    function open(uint256 salt, bool heads) external {
        opening();
        require(keccak256(abi.encode(salt, heads)) == bytes32(commitment), "not what was committed");
        payable(guess == heads ? bob : alice).transfer(2 * stake);
    }
}

contract RefRps is RefCommitted {
    uint256 hand;

    constructor(uint256 c, uint256 s, uint256 p, uint256 o) payable RefCommitted(c, s, p, o) {}

    function play(uint256 hand_) external payable {
        require(hand_ < 3, "not a hand");
        joining();
        hand = hand_;
    }

    function open(uint256 salt, uint256 a) external {
        opening();
        require(a < 3, "not a hand");
        require(keccak256(abi.encode(salt, a)) == bytes32(commitment), "not what was committed");
        if (a == hand) {
            payable(alice).transfer(stake);
            payable(bob).transfer(stake);
        } else {
            payable(a == (hand + 1) % 3 ? alice : bob).transfer(2 * stake);
        }
    }
}

contract RefShop {
    address immutable merchant = msg.sender;
    uint256 immutable unitPrice;
    uint256 left;

    event sold(address buyer, uint256 quantity);

    constructor(uint256 price_, uint256 stock_) payable {
        require(msg.value == 0 && price_ > 0, "the price is positive");
        require(stock_ <= type(uint256).max / price_, "the stock is worth at most UInt.max");
        (unitPrice, left) = (price_, stock_);
    }

    function price() external view returns (uint256) {
        require(left > 0, "sold out");
        return unitPrice;
    }

    function stock() external view returns (uint256) {
        require(left > 0, "sold out");
        return left;
    }

    function buy(uint256 quantity) external payable returns (uint256) {
        require(left > 0 && quantity <= left, "not enough stock");
        require(msg.value == quantity * unitPrice, "pay the price");
        left -= quantity;
        emit sold(msg.sender, quantity);
        payable(merchant).transfer(msg.value);
        return left;
    }
}

contract RefEscrow {
    address immutable buyer = msg.sender;
    address immutable seller;
    uint256 immutable amount;
    uint256 immutable deadline;
    bool over;

    constructor(address seller_, uint256 amount_, uint256 deadline_) payable {
        require(msg.value == amount_, "pay the amount");
        (seller, amount, deadline) = (seller_, amount_, deadline_);
    }

    function decide(bool approved) external {
        require(!over && block.number < deadline && msg.sender == buyer, "only the buyer, in time");
        over = true;
        payable(approved ? seller : buyer).transfer(amount);
    }

    function recover() external {
        // F2: the buyer is the only participant.
        require(!over && block.number >= deadline && msg.sender == buyer, "not yet, or not the buyer");
        over = true;
        payable(buyer).transfer(amount);
    }
}

contract RefAuction {
    address immutable seller = msg.sender;
    uint256 immutable deadline;
    address leader = msg.sender;
    uint256 highest;
    uint256 held;
    bool over;

    constructor(uint256 reserve, uint256 deadline_) payable {
        require(msg.value == 0, "nothing to pay");
        (highest, deadline) = (reserve, deadline_);
    }

    function bid(uint256 amount) external payable {
        require(!over && block.number < deadline, "closed");
        require(amount > highest && msg.value == amount, "bid more than the highest bid");
        (address last, uint256 refund) = (leader, held);
        (leader, highest, held) = (msg.sender, amount, amount);
        payable(last).transfer(refund);
    }

    function close() external {
        // F5: only the seller can close.
        require(!over && block.number >= deadline && msg.sender == seller, "not yet, or not the seller");
        over = true;
        payable(seller).transfer(held);
    }
}

contract RefMultisig {
    address immutable a;
    address immutable b;
    address immutable c;
    uint256 funds;
    address by;
    uint256 public count;
    address public payee;
    uint256 public amount;

    constructor(address a_, address b_, address c_) payable {
        require(msg.value == 0 && a_ != b_ && b_ != c_ && a_ != c_, "three different owners");
        (a, b, c) = (a_, b_, c_);
    }

    modifier onlyOwner() {
        require(msg.sender == a || msg.sender == b || msg.sender == c, "only an owner");
        _;
    }

    function deposit(uint256 n) external payable returns (uint256) {
        require(msg.value == n, "pay the amount");
        funds += n;
        return funds;
    }

    function propose(address payee_, uint256 amount_) external onlyOwner returns (uint256) {
        (by, payee, amount) = (msg.sender, payee_, amount_);
        return ++count;
    }

    function approve(uint256 id, address to, uint256 value) external onlyOwner returns (uint256) {
        if (by == address(0)) return funds;
        require(msg.sender != by, "a different owner approves");
        require(id == count && to == payee && value == amount, "another payment");
        require(amount <= funds, "not enough funds");
        funds -= amount;
        by = address(0);
        payable(payee).transfer(amount);
        return funds;
    }
}

contract RefGranary {
    enum Member {
        No,
        Waiting,
        Served
    }

    mapping(address => Member) status;
    uint256 grain;
    uint256 hungry;

    function join() external returns (uint256) {
        require(status[msg.sender] == Member.No, "already a member");
        status[msg.sender] = Member.Waiting;
        return ++hungry;
    }

    function donate(uint256 amount) external payable returns (uint256) {
        require(msg.value == amount, "pay the amount");
        grain += amount;
        return grain;
    }

    function takeRation() external returns (uint256 ration) {
        require(status[msg.sender] == Member.Waiting, "one ration for each member");
        status[msg.sender] = Member.Served;
        ration = grain / hungry;
        hungry--;
        grain -= ration;
        payable(msg.sender).transfer(ration);
    }
}

contract RefCoordination {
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

    modifier open() {
        require(!over && block.number < deadline, "closed");
        _;
    }

    function accept() external open returns (bool) {
        require(msg.sender == first || msg.sender == second, "only a named worker");
        if (msg.sender == first) one = true;
        else two = true;
        return one && two;
    }

    function execute() external open {
        require(one && two, "both workers must accept first");
        over = true;
        payable(first).transfer(share);
        payable(second).transfer(share);
    }

    function cancel() external open {
        require(msg.sender == proposer && !(one && two), "only the proposer, before both accept");
        over = true;
        payable(proposer).transfer(2 * share);
    }

    function expire() external {
        require(!over && block.number >= deadline && msg.sender == proposer, "not yet, or not the proposer");
        over = true;
        payable(proposer).transfer(2 * share);
    }
}

contract RefTreasury {
    address immutable merchant = msg.sender;
    uint256 treasury;

    function pay(uint256 amount) external payable returns (uint256) {
        require(msg.value == amount, "pay the amount");
        treasury += amount;
        return treasury;
    }

    function spend(uint256 amount) external returns (uint256) {
        require(msg.sender == merchant, "only the merchant");
        require(amount <= treasury, "not enough in the treasury");
        treasury -= amount;
        payable(merchant).transfer(amount);
        return treasury;
    }
}

contract RefVault {
    event deposited(address who, uint256 amount);
    event withdrew(address who, uint256 amount);

    address immutable token;
    mapping(address => uint256) public balanceOf;
    uint256 total;

    constructor(address token_) {
        token = token_;
    }

    // Succeeds if the token returns `true` or nothing.
    function move(bytes memory data) internal {
        (bool ok, bytes memory ret) = token.call(data);
        require(ok && token.code.length > 0 && (ret.length == 0 || abi.decode(ret, (bool))), "token");
    }

    function deposit(uint256 amount) external returns (uint256) {
        require(amount > 0, "deposit something");
        require(amount < type(uint256).max - total, "the vault is full");
        total += amount;
        balanceOf[msg.sender] += amount;
        move(abi.encodeWithSignature("transferFrom(address,address,uint256)", msg.sender, address(this), amount));
        emit deposited(msg.sender, amount);
        return balanceOf[msg.sender];
    }

    function withdraw(uint256 amount) external returns (uint256) {
        require(amount <= balanceOf[msg.sender], "more than you have");
        balanceOf[msg.sender] -= amount;
        total -= amount;
        move(abi.encodeWithSignature("transfer(address,uint256)", msg.sender, amount));
        emit withdrew(msg.sender, amount);
        return balanceOf[msg.sender];
    }
}

contract RefPullAuction {
    address immutable seller = msg.sender;
    uint256 immutable deadline;
    mapping(address => uint256) public owed;
    address leader;
    uint256 highest;
    uint256 held;
    bool closed;

    constructor(uint256 reserve, uint256 deadline_) payable {
        require(msg.value == 0, "nothing to pay");
        (highest, deadline) = (reserve, deadline_);
    }

    function bid(uint256 amount) external payable {
        require(!closed && block.number < deadline, "closed");
        require(amount > highest && msg.value == amount, "bid more than the highest bid");
        owed[leader] += held;
        (leader, highest, held) = (msg.sender, amount, amount);
    }

    function close() external {
        require(!closed && block.number >= deadline, "not yet, or closed");
        closed = true;
        owed[seller] += held;
    }

    function collect() external returns (uint256 mine) {
        mine = owed[msg.sender];
        owed[msg.sender] = 0;
        payable(msg.sender).transfer(mine);
    }
}
