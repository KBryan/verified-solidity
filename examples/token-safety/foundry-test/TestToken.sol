// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.26;

interface IHook {
    function onToken(address token, bool sending) external;
}

/// A token whose behaviour the test chooses. The tests of verified-atomic-swap
/// and verified-secured-loan use it too.
contract TestToken {
    enum Returns {
        True,
        Nothing, // as USDT does
        False, // and moves nothing
        Two // a word that is not a `bool`
    }

    Returns public returns_;
    // Calls the sender before a transfer and the recipient after it, as ERC-777 does.
    bool public hooks;
    mapping(address => uint256) public balanceOf;
    mapping(address => mapping(address => uint256)) public allowance;

    function set(Returns r, bool h) external {
        (returns_, hooks) = (r, h);
    }

    function mint(address to, uint256 amount) external {
        balanceOf[to] += amount;
    }

    function approve(address spender, uint256 amount) external {
        allowance[msg.sender][spender] = amount;
        finish();
    }

    function transfer(address to, uint256 amount) external {
        move(msg.sender, to, amount);
        finish();
    }

    function transferFrom(address from, address to, uint256 amount) external {
        if (returns_ != Returns.False) allowance[from][msg.sender] -= amount;
        move(from, to, amount);
        finish();
    }

    function move(address from, address to, uint256 amount) internal {
        if (returns_ == Returns.False) return;
        if (amount > 0) hook(from, true);
        balanceOf[from] -= amount;
        balanceOf[to] += amount;
        if (amount > 0) hook(to, false);
    }

    function hook(address who, bool sending) internal {
        if (!hooks || who.code.length == 0) return;
        // Contracts that do not know the hook are left alone; one that does
        // decides whether the transfer goes on.
        (bool ok, bytes memory ret) = who.call(abi.encodeCall(IHook.onToken, (address(this), sending)));
        if (!ok && ret.length > 0) {
            assembly {
                revert(add(ret, 32), mload(ret))
            }
        }
    }

    function finish() internal view {
        Returns r = returns_;
        if (r == Returns.Nothing) {
            assembly {
                return(0, 0)
            }
        }
        uint256 word = r == Returns.True ? 1 : r == Returns.Two ? 2 : 0;
        assembly {
            mstore(0, word)
            return(0, 32)
        }
    }
}
