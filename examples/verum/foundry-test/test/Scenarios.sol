// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.26;

import "./Playground.t.sol";
import "./Reference.sol";

// Runs a generated contract and its hand-written reference side by side, and
// one complete, successful use of each playground contract.

abstract contract Pair is Playground {
    address constant payee = address(0x9A7EE);
    address ref;
    // Everyone whose balance is watched. All start each step with nothing, and
    // the caller with exactly what they send.
    address[5] watched = [host, alice, bob, carol, payee];

    struct Outcome {
        bool ok;
        bytes ret;
        uint256[5] paid;
    }

    function create(address by, uint256 value, bytes memory code) internal returns (address a) {
        vm.deal(by, value);
        vm.prank(by);
        assembly {
            a := create(value, add(code, 0x20), mload(code))
        }
    }

    // Deploys both; they must agree on whether that is allowed.
    function open(string memory name, uint256 value, bytes memory genArgs, bytes memory refCode)
        internal
        returns (bool)
    {
        app = create(host, value, abi.encodePacked(vm.getCode(string.concat(name, ".sol:ReachContract")), genArgs));
        ref = create(host, value, refCode);
        require((app == address(0)) == (ref == address(0)), "deploy: one is refused");
        return app != address(0);
    }

    function run(address target, address who, uint256 value, bytes memory data) internal returns (Outcome memory o) {
        for (uint256 i = 0; i < 5; i++) vm.deal(watched[i], 0);
        vm.deal(who, value);
        vm.prank(who);
        (o.ok, o.ret) = target.call{value: value}(data);
        for (uint256 i = 0; i < 5; i++) o.paid[i] = watched[i].balance;
    }

    function word(bytes memory ret) internal pure returns (uint256) {
        require(ret.length >= 32, "no return value");
        return abi.decode(ret, (uint256));
    }
}

abstract contract Scenario is Pair {
    uint256 constant salt = 777;

    // `held` is what the program says it holds after the step.
    function step(address who, uint256 value, bytes memory g, bytes memory r, uint256 held) internal virtual;
    function begin(string memory name, uint256 value, bytes memory genArgs, bytes memory refCode) internal virtual;
    function play() internal virtual;

    function timed(string memory sig) internal pure returns (bytes memory) {
        return abi.encodeWithSignature(sig, 0);
    }
}

abstract contract HelloScenario is Scenario {
    function play() internal override {
        begin("01-hello", 0, abi.encode(0), type(RefHello).creationCode);
        step(alice, 0, abi.encodeWithSignature("Guest_wave()"), abi.encodeCall(RefHello.wave, ()), 0);
    }
}

abstract contract CalculatorScenario is Scenario {
    function play() internal override {
        begin("02-calculator", 0, abi.encode(0), type(RefCalculator).creationCode);
        step(
            alice,
            0,
            abi.encodeWithSignature("Calc_average(uint256,uint256)", 9, 4),
            abi.encodeCall(RefCalculator.average, (9, 4)),
            0
        );
        step(
            alice,
            0,
            abi.encodeWithSignature("Calc_divide(uint256,uint256)", 9, 4),
            abi.encodeCall(RefCalculator.divide, (9, 4)),
            0
        );
    }
}

abstract contract HealthScenario is Scenario {
    function play() internal override {
        begin("03-health", 0, abi.encode(0), type(RefHealth).creationCode);
        step(alice, 0, abi.encodeWithSignature("Player_hit(uint256)", 30), abi.encodeCall(RefHealth.hit, (30)), 0);
        step(alice, 0, abi.encodeWithSignature("Player_drink(uint256)", 9), abi.encodeCall(RefHealth.drink, (9)), 0);
    }
}

abstract contract InventoryScenario is Scenario {
    function play() internal override {
        begin("04-inventory", 0, abi.encode(0), type(RefInventory).creationCode);
        step(
            alice,
            0,
            abi.encodeWithSignature("Player_takePotion(uint256)", 2),
            abi.encodeCall(RefInventory.takePotion, (2)),
            0
        );
        step(alice, 0, abi.encodeWithSignature("Player_use()"), abi.encodeCall(RefInventory.use, ()), 0);
        step(
            alice,
            0,
            abi.encodeWithSignature("Player_takeSword(uint256)", 7),
            abi.encodeCall(RefInventory.takeSword, (7)),
            0
        );
    }
}

abstract contract CoinTossScenario is Scenario {
    function play() internal override {
        uint256 c = uint256(keccak256(abi.encode(salt, true)));
        uint256 n = block.number;
        begin(
            "05-coin-toss",
            50,
            abi.encode(0, c, 50, n + 10, n + 20),
            abi.encodePacked(type(RefCoinToss).creationCode, abi.encode(c, 50, n + 10, n + 20))
        );
        step(
            bob,
            50,
            abi.encodeWithSignature("_reachp_1((uint256,bool))", 0, true),
            abi.encodeCall(RefCoinToss.play, (true)),
            100
        );
        step(
            host,
            0,
            abi.encodeWithSignature("_reachp_3((uint256,uint256,bool))", 0, salt, true),
            abi.encodeCall(RefCoinToss.open, (salt, true)),
            0
        );
    }
}

abstract contract RpsScenario is Scenario {
    function play() internal override {
        uint256 c = uint256(keccak256(abi.encode(salt, 1)));
        uint256 n = block.number;
        begin(
            "06-rock-paper-scissors",
            50,
            abi.encode(0, c, 50, n + 10, n + 20),
            abi.encodePacked(type(RefRps).creationCode, abi.encode(c, 50, n + 10, n + 20))
        );
        step(
            bob,
            50,
            abi.encodeWithSignature("_reachp_1((uint256,uint256))", 0, 0),
            abi.encodeCall(RefRps.play, (0)),
            100
        );
        step(
            host,
            0,
            abi.encodeWithSignature("_reachp_3((uint256,uint256,uint256))", 0, salt, 1),
            abi.encodeCall(RefRps.open, (salt, 1)),
            0
        );
    }
}

abstract contract ShopScenario is Scenario {
    function play() internal override {
        begin(
            "07-merchant-shop",
            0,
            abi.encode(0, 3, 10),
            abi.encodePacked(type(RefShop).creationCode, abi.encode(3, 10))
        );
        step(alice, 12, abi.encodeWithSignature("Customer_buy(uint256)", 4), abi.encodeCall(RefShop.buy, (4)), 0);
        step(bob, 18, abi.encodeWithSignature("Customer_buy(uint256)", 6), abi.encodeCall(RefShop.buy, (6)), 0);
    }
}

abstract contract EscrowScenario is Scenario {
    function play() internal override {
        uint256 d = block.number + 10;
        begin(
            "08-escrow",
            50,
            abi.encode(0, bob, 50, d),
            abi.encodePacked(type(RefEscrow).creationCode, abi.encode(bob, 50, d))
        );
        step(
            host,
            0,
            abi.encodeWithSignature("_reachp_1((uint256,bool))", 0, true),
            abi.encodeCall(RefEscrow.decide, (true)),
            0
        );
    }
}

abstract contract AuctionScenario is Scenario {
    function play() internal override {
        uint256 d = block.number + 10;
        begin(
            "09-auction", 0, abi.encode(0, 5, d), abi.encodePacked(type(RefAuction).creationCode, abi.encode(5, d))
        );
        step(alice, 6, abi.encodeWithSignature("Bidder_bid(uint256)", 6), abi.encodeCall(RefAuction.bid, (6)), 6);
        step(bob, 9, abi.encodeWithSignature("Bidder_bid(uint256)", 9), abi.encodeCall(RefAuction.bid, (9)), 9);
        vm.roll(d);
        step(host, 0, timed("_reachp_3((uint256))"), abi.encodeCall(RefAuction.close, ()), 0);
    }
}

abstract contract MultisigScenario is Scenario {
    function play() internal override {
        begin(
            "10-multisig-treasury",
            0,
            abi.encode(0, alice, bob, carol),
            abi.encodePacked(type(RefMultisig).creationCode, abi.encode(alice, bob, carol))
        );
        step(
            host,
            100,
            abi.encodeWithSignature("Anyone_deposit(uint256)", 100),
            abi.encodeCall(RefMultisig.deposit, (100)),
            100
        );
        step(
            alice,
            0,
            abi.encodeWithSignature("Owner_propose(address,uint256)", payee, 60),
            abi.encodeCall(RefMultisig.propose, (payee, 60)),
            100
        );
        step(
            bob,
            0,
            abi.encodeWithSignature("Owner_approve(uint256,address,uint256)", 1, payee, 60),
            abi.encodeCall(RefMultisig.approve, (1, payee, 60)),
            40
        );
    }
}

abstract contract GranaryScenario is Scenario {
    function play() internal override {
        begin("11-village-granary", 0, abi.encode(0), type(RefGranary).creationCode);
        step(alice, 0, abi.encodeWithSignature("Villager_join()"), abi.encodeCall(RefGranary.join, ()), 0);
        step(bob, 0, abi.encodeWithSignature("Villager_join()"), abi.encodeCall(RefGranary.join, ()), 0);
        step(
            carol,
            100,
            abi.encodeWithSignature("Villager_donate(uint256)", 100),
            abi.encodeCall(RefGranary.donate, (100)),
            100
        );
        step(alice, 0, abi.encodeWithSignature("Villager_takeRation()"), abi.encodeCall(RefGranary.takeRation, ()), 50);
    }
}

abstract contract CoordinationScenario is Scenario {
    function play() internal override {
        uint256 d = block.number + 10;
        begin(
            "12-agent-coordination",
            20,
            abi.encode(0, alice, bob, 10, d),
            abi.encodePacked(type(RefCoordination).creationCode, abi.encode(alice, bob, 10, d))
        );
        step(alice, 0, abi.encodeWithSignature("Worker_accept()"), abi.encodeCall(RefCoordination.accept, ()), 20);
        step(bob, 0, abi.encodeWithSignature("Worker_accept()"), abi.encodeCall(RefCoordination.accept, ()), 20);
        step(carol, 0, abi.encodeWithSignature("Agent_execute()"), abi.encodeCall(RefCoordination.execute, ()), 0);
    }
}

abstract contract TreasuryScenario is Scenario {
    function play() internal override {
        begin("merchant-treasury", 0, abi.encode(0), type(RefTreasury).creationCode);
        step(
            alice, 100, abi.encodeWithSignature("Customer_pay(uint256)", 100), abi.encodeCall(RefTreasury.pay, (100)), 100
        );
        step(host, 0, abi.encodeWithSignature("Owner_spend(uint256)", 60), abi.encodeCall(RefTreasury.spend, (60)), 40);
    }
}

abstract contract VaultScenario is Scenario, VaultHost {
    function play() internal override {
        token = new TestToken(TestToken.Kind.Plain);
        begin(
            "13-token-vault",
            0,
            abi.encode(0, token),
            abi.encodePacked(type(RefVault).creationCode, abi.encode(token))
        );
        fund(token, alice, 1000, app);
        fund(token, bob, 1000, app);
        fund(token, alice, 1000, ref);
        fund(token, bob, 1000, ref);
        step(alice, 0, deposit(100), abi.encodeCall(RefVault.deposit, (100)), 0);
        step(bob, 0, deposit(50), abi.encodeCall(RefVault.deposit, (50)), 0);
        step(alice, 0, deposit(10), abi.encodeCall(RefVault.deposit, (10)), 0);
        step(alice, 0, withdraw(60), abi.encodeCall(RefVault.withdraw, (60)), 0);
        step(alice, 0, withdraw(50), abi.encodeCall(RefVault.withdraw, (50)), 0);
        require(token.balanceOf(app) == 50, "bob's tokens");
    }
}

abstract contract PullAuctionScenario is Scenario {
    function play() internal override {
        uint256 d = block.number + 10;
        begin(
            "14-pull-auction",
            0,
            abi.encode(0, 5, d),
            abi.encodePacked(type(RefPullAuction).creationCode, abi.encode(5, d))
        );
        bytes memory collect = abi.encodeWithSignature("Anyone_collect()");
        step(alice, 6, abi.encodeWithSignature("Bidder_bid(uint256)", 6), abi.encodeCall(RefPullAuction.bid, (6)), 6);
        step(bob, 9, abi.encodeWithSignature("Bidder_bid(uint256)", 9), abi.encodeCall(RefPullAuction.bid, (9)), 15);
        step(alice, 0, collect, abi.encodeCall(RefPullAuction.collect, ()), 9);
        vm.roll(d);
        step(carol, 0, abi.encodeWithSignature("Anyone_close()"), abi.encodeCall(RefPullAuction.close, ()), 9);
        step(host, 0, collect, abi.encodeCall(RefPullAuction.collect, ()), 0);
    }
}
