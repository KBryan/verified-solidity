// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.26;

import "./Scenarios.sol";

// Every complete use of each playground contract, with a wallet in the place of
// everyone who takes part. A wallet writes to storage when it is paid, which
// needs more than the 2,300 gas of Solidity's `.transfer`, and then calls the
// contract again, as whoever was paid. All must go as it does for other
// accounts: Differential.t.sol compares those with the references.

contract WalletCode {
    address immutable app;
    uint256 public received;
    uint256 public entered;
    bytes[] again;

    // `app` is part of the code, which is what is copied to the accounts.
    constructor(address app_) {
        app = app_;
    }

    function watch(bytes calldata data) external {
        again.push(data);
    }

    receive() external payable {
        received++;
        // The step that is paying, and all that came before it.
        for (uint256 i = 0; i < again.length; i++) {
            (bool ok,) = app.call(again[i]);
            if (ok) entered++;
        }
        bytes[2] memory views =
            [abi.encodeWithSignature("_reachCurrentState()"), abi.encodeWithSignature("_reachCurrentTime()")];
        for (uint256 i = 0; i < 2; i++) {
            (bool ok,) = app.staticcall(views[i]);
            if (ok) entered++;
        }
    }
}

interface VmEtch {
    function etch(address, bytes calldata) external;
}

abstract contract Wallets is Scenario {
    uint256 steps;

    function begin(string memory name, uint256 value, bytes memory genArgs, bytes memory) internal override {
        app = create(host, value, abi.encodePacked(vm.getCode(string.concat(name, ".sol:ReachContract")), genArgs));
        require(app != address(0), "deploy");
        bytes memory code = address(new WalletCode(app)).code;
        for (uint256 i = 0; i < 5; i++) VmEtch(address(vm)).etch(watched[i], code);
    }

    function step(address who, uint256 value, bytes memory g, bytes memory, uint256 held) internal override {
        steps++;
        for (uint256 i = 0; i < 5; i++) WalletCode(payable(watched[i])).watch(g);
        require(run(app, who, value, g).ok, "a legitimate step was refused");
        require(app.balance == held, "the contract's balance");
    }

    function received() internal view returns (uint256 n) {
        for (uint256 i = 0; i < 5; i++) {
            WalletCode w = WalletCode(payable(watched[i]));
            require(w.entered() == 0, "the contract was entered during a payment");
            n += w.received();
        }
    }

    function test_wallets_are_paid_and_cannot_call_back() public {
        play();
        require(steps > 0 && received() > 0, "nobody was paid");
    }
}

contract CoinTossWallets is Wallets, CoinTossScenario {}

contract RpsWallets is Wallets, RpsScenario {}

contract ShopWallets is Wallets, ShopScenario {}

contract EscrowWallets is Wallets, EscrowScenario {}

contract AuctionWallets is Wallets, AuctionScenario {}

contract MultisigWallets is Wallets, MultisigScenario {}

contract GranaryWallets is Wallets, GranaryScenario {}

contract CoordinationWallets is Wallets, CoordinationScenario {}

contract PullAuctionWallets is Wallets, PullAuctionScenario {}

contract TreasuryWallets is Wallets, TreasuryScenario {}
