// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.26;

/// A wallet whose behaviour the test chooses. The tests of verified-bank,
/// verified-escrow-deadline and verified-secured-loan use it too.
contract Wallet {
    enum Act {
        Take,
        Store, // writes to storage, which 2,300 gas does not allow
        Refuse,
        Return, // a lot of data
        Spin, // uses all the gas that it is given
        Back, // sends the money back, and takes it if that is refused
        Attack, // calls the contract again, whoever pays
        Insist // the same, and refuses the money if that is refused
    }

    Act act;
    address app;
    bytes[] again;
    string view_;
    uint256 left;
    uint256 public received;
    uint256 public tried;
    // What was allowed while being paid.
    uint256 public entered;
    uint256 public viewed;
    uint256 public bounced;

    /// Does nothing special until this is called.
    function set(Act a, address app_, bytes[] memory again_, string memory v) public {
        (act, app, again, view_) = (a, app_, again_, v);
        // More than any program here allows, and few enough that the money lasts.
        (left, received, tried, entered, viewed, bounced) = (8, 0, 0, 0, 0, 0);
    }

    function set(Act a) external {
        set(a, address(0), new bytes[](0), "");
    }

    function run(address a, uint256 value, bytes calldata data) external returns (bool ok) {
        (ok,) = a.call{value: value}(data);
    }

    function deploy(bytes memory code, uint256 value) external returns (address a) {
        assembly {
            a := create(value, add(code, 32), mload(code))
        }
        require(a != address(0), "deploy");
    }

    receive() external payable {
        if (act == Act.Take) return;
        if (act == Act.Refuse) revert("refused");
        if (act == Act.Spin) while (true) {}
        received++;
        if (act == Act.Return) {
            assembly {
                return(0, 300000)
            }
        }
        if (act == Act.Back) {
            (bool ok,) = msg.sender.call{value: msg.value}("");
            if (ok) bounced++;
        }
        if (act == Act.Attack || act == Act.Insist) attack();
    }

    function attack() internal {
        if (left == 0) return;
        left--;
        tried++;
        uint256 before = entered;
        if (bytes(view_).length > 0) look(abi.encodeWithSignature(view_));
        look(abi.encodeWithSignature("_reachCurrentState()"));
        look(abi.encodeWithSignature("_reachCurrentTime()"));
        for (uint256 i = 0; i < again.length; i++) {
            (bool ok,) = app.call(again[i]);
            // A contract under construction has no code, and accepts anything.
            if (ok && app.code.length > 0) entered++;
        }
        require(act != Act.Insist || entered > before, "insisted");
    }

    function look(bytes memory data) internal {
        (bool ok, bytes memory ret) = app.staticcall(data);
        if (ok && ret.length > 0) viewed++;
    }
}
