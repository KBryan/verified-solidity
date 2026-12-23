// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.26;

import "./Scenarios.sol";

// The verifier reasons about the balance the program records. The contract's
// actual balance can be larger, because anyone can send it ether outside the
// program. These tests run each contract while that happens, and check that
// actual == recorded + stray, and that nobody is paid differently.

contract Forcer {
    constructor(address payable to) payable {
        selfdestruct(to);
    }
}

abstract contract Balance is Scenario {
    enum Stray {
        None,
        Plain,
        WrongName,
        Forced
    }

    Stray kind;
    uint256 stray;
    uint256 steps;
    // Everything the scenario pays to anyone, in order.
    bytes32 payments;

    function send() internal {
        if (kind == Stray.None) return;
        vm.deal(address(this), 7);
        bool ok = true;
        if (kind == Stray.Plain) (ok,) = app.call{value: 7}("");
        else if (kind == Stray.WrongName) (ok,) = app.call{value: 7}(abi.encodeWithSignature("noSuchFunction(uint256)", 7));
        else new Forcer{value: 7}(payable(app));
        require(ok, "stray ether is now refused: update the guarantees page and the README");
        stray += 7;
    }

    function begin(string memory name, uint256 value, bytes memory genArgs, bytes memory refCode) internal override {
        // Exactly the amount due, or nothing is deployed.
        noDeploy(name, value + 1, genArgs);
        if (value > 0) noDeploy(name, value - 1, genArgs);
        require(open(name, value, genArgs, refCode), "deploy");
        require(app.balance == value, "deployed with the amount due");
        send();
    }

    function step(address who, uint256 value, bytes memory g, bytes memory, uint256 held) internal override {
        require(!run(app, who, value + 1, g).ok, "one wei too much is accepted");
        if (value > 0) require(!run(app, who, value - 1, g).ok, "one wei too little is accepted");
        Outcome memory o = run(app, who, value, g);
        require(o.ok, "a legitimate step was refused");
        payments = keccak256(abi.encode(payments, o.paid, o.ret));
        require(app.balance == held + stray, "actual is not recorded plus stray");
        steps++;
        send();
    }

    function complete(Stray k) internal returns (bytes32) {
        (kind, stray, steps, payments) = (k, 0, 0, 0);
        play();
        require(steps > 0, "nothing ran");
        return payments;
    }

    function test_stray_ether_changes_nothing() public {
        bytes32 clean = complete(Stray.None);
        require(complete(Stray.Plain) == clean, "plain");
        require(complete(Stray.WrongName) == clean, "wrong name");
        require(complete(Stray.Forced) == clean, "forced");
    }

    // F7: the contract takes stray ether, before, during and after the
    // program, and no step can move it.
    function test_known_limit_stray_ether_is_accepted_and_stays() public {
        complete(Stray.Plain);
        require(stray == 7 * (steps + 1) && app.balance >= stray, "stray ether left the contract");
    }
}

contract HelloBalance is Balance, HelloScenario {}

contract CalculatorBalance is Balance, CalculatorScenario {}

contract HealthBalance is Balance, HealthScenario {}

contract InventoryBalance is Balance, InventoryScenario {}

contract CoinTossBalance is Balance, CoinTossScenario {}

contract RpsBalance is Balance, RpsScenario {}

contract ShopBalance is Balance, ShopScenario {}

contract EscrowBalance is Balance, EscrowScenario {}

contract AuctionBalance is Balance, AuctionScenario {}

contract MultisigBalance is Balance, MultisigScenario {
    // The surplus cannot be spent, even when two owners agree.
    function test_the_surplus_cannot_be_withdrawn() public {
        complete(Stray.Plain);
        require(app.balance == 40 + stray, "held");
        require(run(app, alice, 0, abi.encodeWithSignature("Owner_propose(address,uint256)", payee, 41)).ok, "propose");
        require(!run(app, bob, 0, abi.encodeWithSignature("Owner_approve(uint256,address,uint256)", 2, payee, 41)).ok, "spent stray ether");
    }
}

contract GranaryBalance is Balance, GranaryScenario {}

contract CoordinationBalance is Balance, CoordinationScenario {}

contract TreasuryBalance is Balance, TreasuryScenario {
    function test_the_surplus_cannot_be_withdrawn() public {
        complete(Stray.Plain);
        require(app.balance == 40 + stray, "held");
        require(!run(app, host, 0, abi.encodeWithSignature("Owner_spend(uint256)", 41)).ok, "spent stray ether");
        require(run(app, host, 0, abi.encodeWithSignature("Owner_spend(uint256)", 40)).ok, "the rest");
        require(app.balance == stray, "only stray ether is left");
    }
}
