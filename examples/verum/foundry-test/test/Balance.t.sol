// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.26;

import "./Scenarios.sol";

// The verifier reasons about the balance the program records. The contract
// refuses ether that is sent outside the program, but its actual balance can
// still be larger, because ether can be forced in. These tests try both before,
// during and after each program, and check that actual == recorded + stray, and
// that nobody is paid differently.

contract Forcer {
    constructor(address payable to) payable {
        selfdestruct(to);
    }
}

abstract contract Balance is Scenario {
    enum Stray {
        None,
        Refused,
        Forced
    }

    Stray kind;
    uint256 stray;
    uint256 steps;
    uint256 tried;
    // Everything the scenario pays to anyone, in order.
    bytes32 payments;

    function send() internal {
        if (kind == Stray.None) return;
        vm.deal(address(this), 7);
        if (kind == Stray.Forced) {
            new Forcer{value: 7}(payable(app));
            stray += 7;
            return;
        }
        bytes memory wrongName = abi.encodeWithSignature("noSuchFunction(uint256)", 7);
        refused(7, "", "a plain send was accepted");
        refused(7, wrongName, "a wrong name was accepted with ether");
        refused(0, wrongName, "a wrong name was accepted");
        tried++;
    }

    function refused(uint256 value, bytes memory data, string memory why) internal {
        uint256 held = app.balance;
        (bool ok,) = app.call{value: value}(data);
        require(!ok, why);
        require(app.balance == held, "a refused send changed the balance");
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
        (kind, stray, steps, tried, payments) = (k, 0, 0, 0, 0);
        play();
        require(steps > 0, "nothing ran");
        return payments;
    }

    function test_stray_ether_changes_nothing() public {
        bytes32 clean = complete(Stray.None);
        require(complete(Stray.Refused) == clean, "refused");
        require(complete(Stray.Forced) == clean, "forced");
    }

    // F7: plain sends and wrong names are refused after the deployment and
    // after every step, the last of which ends the program if it can end.
    function test_stray_ether_is_refused() public {
        complete(Stray.Refused);
        require(tried == steps + 1 && stray == 0, "not tried everywhere");
    }

    // Nothing can stop forced ether, and no step can move it.
    function test_forced_ether_stays() public {
        complete(Stray.Forced);
        require(stray == 7 * (steps + 1) && app.balance >= stray, "forced ether left the contract");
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
        complete(Stray.Forced);
        require(app.balance == 40 + stray, "held");
        require(run(app, alice, 0, abi.encodeWithSignature("Owner_propose(address,uint256)", payee, 41)).ok, "propose");
        require(!run(app, bob, 0, abi.encodeWithSignature("Owner_approve(uint256,address,uint256)", 2, payee, 41)).ok, "spent stray ether");
    }
}

contract GranaryBalance is Balance, GranaryScenario {}

contract CoordinationBalance is Balance, CoordinationScenario {}

// It takes a token and no ether.
contract VaultBalance is Balance, VaultScenario {}

contract PullAuctionBalance is Balance, PullAuctionScenario {}

contract TreasuryBalance is Balance, TreasuryScenario {
    function test_the_surplus_cannot_be_withdrawn() public {
        complete(Stray.Forced);
        require(app.balance == 40 + stray, "held");
        require(!run(app, host, 0, abi.encodeWithSignature("Owner_spend(uint256)", 41)).ok, "spent stray ether");
        require(run(app, host, 0, abi.encodeWithSignature("Owner_spend(uint256)", 40)).ok, "the rest");
        require(app.balance == stray, "only stray ether is left");
    }
}
