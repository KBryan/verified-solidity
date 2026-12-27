// SPDX-License-Identifier: Apache-2.0
pragma solidity 0.8.26;

interface IERC20 {
    function transfer(address to, uint256 amount) external returns (bool);
    function transferFrom(address from, address to, uint256 amount) external returns (bool);
}

// A vault for one token. It runs behind a proxy, so what it knows of the token
// is in its code.
contract GoodVault {
    IERC20 public immutable token;
    mapping(address => uint256) public balanceOf;

    constructor(IERC20 token_) {
        token = token_;
    }

    function deposit(uint256 amount) external returns (uint256) {
        require(amount > 0, "deposit something");
        balanceOf[msg.sender] += amount;
        require(token.transferFrom(msg.sender, address(this), amount), "token");
        return balanceOf[msg.sender];
    }

    function withdraw(uint256 amount) external returns (uint256) {
        require(amount <= balanceOf[msg.sender], "more than you have");
        balanceOf[msg.sender] -= amount;
        require(token.transfer(msg.sender, amount), "token");
        return balanceOf[msg.sender];
    }

    function give(address to, uint256 amount) external virtual returns (uint256) {
        require(amount <= balanceOf[msg.sender], "more than you have");
        balanceOf[msg.sender] -= amount;
        balanceOf[to] += amount;
        return balanceOf[msg.sender];
    }
}

// The same, but both balances are read before either is written. So giving to
// oneself makes tokens out of nothing, which others have paid in.
contract BadVault is GoodVault {
    constructor(IERC20 token_) GoodVault(token_) {}

    function give(address to, uint256 amount) external override returns (uint256) {
        (uint256 mine, uint256 theirs) = (balanceOf[msg.sender], balanceOf[to]);
        require(amount <= mine, "more than you have");
        balanceOf[msg.sender] = mine - amount;
        balanceOf[to] = theirs + amount;
        return balanceOf[msg.sender];
    }
}
