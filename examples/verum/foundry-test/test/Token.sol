// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.26;

// An ERC-20 token for the tests, in several kinds. Anyone can mint.
contract TestToken {
    enum Kind {
        Plain,
        Silent, // returns nothing, as USDT does
        Refusing, // returns `false` and moves nothing
        Fee, // the recipient gets one less
        Calling // calls the sender and the recipient, as ERC-777 does
    }

    Kind immutable kind;
    mapping(address => uint256) public balanceOf;
    mapping(address => mapping(address => uint256)) public allowance;
    mapping(address => bool) public blocked;

    constructor(Kind kind_) {
        kind = kind_;
    }

    function mint(address to, uint256 n) external {
        balanceOf[to] += n;
    }

    function block_(address who) external {
        blocked[who] = true;
    }

    function approve(address spender, uint256 n) external returns (bool) {
        allowance[msg.sender][spender] = n;
        return true;
    }

    function transfer(address to, uint256 n) external returns (bool) {
        return move(msg.sender, to, n);
    }

    function transferFrom(address from, address to, uint256 n) external returns (bool) {
        allowance[from][msg.sender] -= n;
        return move(from, to, n);
    }

    function move(address from, address to, uint256 n) internal returns (bool) {
        if (kind == Kind.Refusing) return false;
        require(!blocked[from] && !blocked[to], "blocked");
        if (kind == Kind.Calling) hook(from);
        balanceOf[from] -= n;
        balanceOf[to] += kind == Kind.Fee && n > 0 ? n - 1 : n;
        if (kind == Kind.Calling) hook(to);
        if (kind == Kind.Silent) {
            assembly {
                return(0, 0)
            }
        }
        return true;
    }

    function hook(address who) internal {
        if (who.code.length > 0) {
            (bool ok,) = who.call(abi.encodeWithSignature("onToken()"));
            ok;
        }
    }
}

// Uses the vault, and withdraws again whenever the token calls it.
contract Robber {
    address app;
    uint256 public tried;
    uint256 public entered;

    function start(address app_, TestToken token, uint256 n) external {
        app = app_;
        token.approve(app_, type(uint256).max);
        (bool ok,) = app_.call(abi.encodeWithSignature("Saver_deposit(uint256)", n));
        require(ok, "deposit");
    }

    function withdraw(uint256 n) public returns (bool ok) {
        (ok,) = app.call(abi.encodeWithSignature("Saver_withdraw(uint256)", n));
    }

    function onToken() external {
        if (tried == 8) return;
        tried++;
        if (withdraw(1)) entered++;
    }
}
