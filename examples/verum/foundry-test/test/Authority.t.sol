// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.26;

import "./Scenarios.sol";

// Who may call each function, and when. A row is one function in one state;
// every account below tries it, and exactly the listed ones must succeed.
//
// The verifier proves such a rule only if the program asserts it, so this
// table is the evidence for the rest. scripts/check-verum-guards.py reads the
// rows and fails if a function that changes state has none.
//
// `_reachp_N` are the numbered steps. For a contract with an `api`, one of
// them is a second way to call every `api` function, with its number and
// arguments packed together, so it needs the same rules.

abstract contract Authority is Pair {
    uint256 constant NOBODY = 0;
    uint256 constant HOST = 1; // whoever deployed
    uint256 constant ALICE = 2;
    uint256 constant BOB = 4;
    uint256 constant CAROL = 8;
    uint256 constant ANYONE = 15;

    string level;
    uint256 rows;

    function begin(string memory name, uint256 value, bytes memory args) internal {
        deploy(name, value, args);
        level = name;
    }

    // The contract is named in each row so that the script can read it.
    function row(string memory name, string memory sig, bytes memory args, uint256 value, uint256 allowed) internal {
        require(keccak256(bytes(name)) == keccak256(bytes(level)), "a row for another contract");
        bytes memory data = abi.encodePacked(bytes4(keccak256(bytes(sig))), args);
        for (uint256 i = 0; i < 4; i++) {
            uint256 id = vm.snapshotState();
            bool ok = run(app, watched[i], value, data).ok;
            vm.revertToState(id);
            bool expected = allowed & (1 << i) != 0;
            require(ok == expected, string.concat(sig, ok ? ": accepted from " : ": refused from ", names(i)));
        }
        rows++;
    }

    function names(uint256 i) internal pure returns (string memory) {
        return i == 0 ? "the deployer" : i == 1 ? "alice" : i == 2 ? "bob" : "carol";
    }

    function go(address who, uint256 value, string memory sig, bytes memory args) internal {
        require(run(app, who, value, abi.encodePacked(bytes4(keccak256(bytes(sig))), args)).ok, sig);
    }

    function table() internal virtual;

    function test_who_may_call() public {
        table();
        require(rows > 0, "no rows");
    }
}

contract HelloAuthority is Authority {
    function table() internal override {
        begin("01-hello", 0, abi.encode(0));
        row("01-hello", "Guest_wave()", "", 0, ANYONE);
        row("01-hello", "_reachp_1((uint256,bool))", abi.encode(0, false), 0, ANYONE);
        go(alice, 0, "Guest_wave()", "");
        row("01-hello", "Guest_wave()", "", 0, NOBODY);
        row("01-hello", "_reachp_1((uint256,bool))", abi.encode(0, false), 0, NOBODY);
    }
}

contract CalculatorAuthority is Authority {
    string constant raw = "_reachp_2((uint256,(uint8,(uint256,uint256),(uint256,uint256))))";

    function table() internal override {
        begin("02-calculator", 0, abi.encode(0));
        row("02-calculator", "Calc_average(uint256,uint256)", abi.encode(4, 2), 0, ANYONE);
        row("02-calculator", "Calc_divide(uint256,uint256)", abi.encode(4, 2), 0, ANYONE);
        row("02-calculator", "Calc_divide(uint256,uint256)", abi.encode(4, 0), 0, NOBODY);
        row("02-calculator", "_reachp_2((uint256,(uint8,(uint256,uint256),(uint256,uint256))))", abi.encode(0, 0, 4, 2, 0, 0), 0, ANYONE);
        row("02-calculator", raw, abi.encode(0, 1, 0, 0, 4, 2), 0, ANYONE);
        row("02-calculator", raw, abi.encode(0, 1, 0, 0, 4, 0), 0, NOBODY);
    }
}

contract HealthAuthority is Authority {
    function table() internal override {
        begin("03-health", 0, abi.encode(0));
        row("03-health", "Player_hit(uint256)", abi.encode(1), 0, ANYONE);
        row("03-health", "Player_drink(uint256)", abi.encode(1), 0, ANYONE);
        row("03-health", "_reachp_2((uint256,(uint8,(uint256),(uint256))))", abi.encode(0, 0, 1, 1), 0, ANYONE);
        row("03-health", "_reachp_2((uint256,(uint8,(uint256),(uint256))))", abi.encode(0, 1, 1, 1), 0, ANYONE);
    }
}

contract InventoryAuthority is Authority {
    function table() internal override {
        begin("04-inventory", 0, abi.encode(0));
        row("04-inventory", "Player_takePotion(uint256)", abi.encode(1), 0, ANYONE);
        row("04-inventory", "Player_takeSword(uint256)", abi.encode(1), 0, ANYONE);
        row("04-inventory", "Player_use()", "", 0, ANYONE);
        for (uint256 i = 0; i < 3; i++) {
            row("04-inventory", "_reachp_2((uint256,(uint8,(uint256),(uint256),bool)))", abi.encode(0, i, 1, 1, false), 0, ANYONE);
        }
    }
}

contract CoinTossAuthority is Authority {
    function start() internal {
        uint256 c = uint256(keccak256(abi.encode(7, true)));
        begin("05-coin-toss", 5, abi.encode(0, c, 5, block.number + 10, block.number + 20));
    }

    function all(uint256 play, uint256 noPlay, uint256 open, uint256 noOpen) internal {
        row("05-coin-toss", "_reachp_1((uint256,bool))", abi.encode(0, true), 5, play);
        row("05-coin-toss", "_reachp_2((uint256))", abi.encode(0), 0, noPlay);
        row("05-coin-toss", "_reachp_3((uint256,uint256,bool))", abi.encode(0, 7, true), 0, open);
        row("05-coin-toss", "_reachp_4((uint256))", abi.encode(0), 0, noOpen);
    }

    function table() internal override {
        start();
        all(ANYONE, NOBODY, NOBODY, NOBODY);
        vm.roll(block.number + 10);
        // Bob is not known yet, so anyone can be him.
        all(NOBODY, ANYONE, NOBODY, NOBODY);
        start();
        go(bob, 5, "_reachp_1((uint256,bool))", abi.encode(0, true));
        all(NOBODY, NOBODY, HOST, NOBODY);
        vm.roll(block.number + 20);
        all(NOBODY, NOBODY, NOBODY, HOST | BOB);
        start();
        go(bob, 5, "_reachp_1((uint256,bool))", abi.encode(0, true));
        go(host, 0, "_reachp_3((uint256,uint256,bool))", abi.encode(0, 7, true));
        all(NOBODY, NOBODY, NOBODY, NOBODY);
    }
}

contract RpsAuthority is Authority {
    function start() internal {
        uint256 c = uint256(keccak256(abi.encode(7, 1)));
        begin("06-rock-paper-scissors", 5, abi.encode(0, c, 5, block.number + 10, block.number + 20));
    }

    function all(uint256 play, uint256 noPlay, uint256 open, uint256 noOpen) internal {
        row("06-rock-paper-scissors", "_reachp_1((uint256,uint256))", abi.encode(0, 2), 5, play);
        row("06-rock-paper-scissors", "_reachp_2((uint256))", abi.encode(0), 0, noPlay);
        row("06-rock-paper-scissors", "_reachp_3((uint256,uint256,uint256))", abi.encode(0, 7, 1), 0, open);
        row("06-rock-paper-scissors", "_reachp_4((uint256))", abi.encode(0), 0, noOpen);
    }

    function table() internal override {
        start();
        all(ANYONE, NOBODY, NOBODY, NOBODY);
        vm.roll(block.number + 10);
        all(NOBODY, ANYONE, NOBODY, NOBODY);
        start();
        go(bob, 5, "_reachp_1((uint256,uint256))", abi.encode(0, 2));
        all(NOBODY, NOBODY, HOST, NOBODY);
        vm.roll(block.number + 20);
        all(NOBODY, NOBODY, NOBODY, HOST | BOB);
        start();
        go(bob, 5, "_reachp_1((uint256,uint256))", abi.encode(0, 2));
        go(host, 0, "_reachp_3((uint256,uint256,uint256))", abi.encode(0, 7, 1));
        all(NOBODY, NOBODY, NOBODY, NOBODY);
    }
}

contract ShopAuthority is Authority {
    function all(uint256 quantity, uint256 who) internal {
        row("07-merchant-shop", "Customer_buy(uint256)", abi.encode(quantity), 3 * quantity, who);
        row("07-merchant-shop", "_reachp_2((uint256,(uint256)))", abi.encode(0, quantity), 3 * quantity, who);
    }

    function table() internal override {
        begin("07-merchant-shop", 0, abi.encode(0, 3, 10));
        all(10, ANYONE);
        all(11, NOBODY);
        go(alice, 30, "Customer_buy(uint256)", abi.encode(10));
        all(0, NOBODY);
        // A shop with no stock is over as soon as it opens.
        begin("07-merchant-shop", 0, abi.encode(0, 3, 0));
        all(0, NOBODY);
    }
}

contract EscrowAuthority is Authority {
    function start(address seller) internal {
        begin("08-escrow", 5, abi.encode(0, seller, 5, block.number + 10));
    }

    function all(uint256 decide, uint256 recover) internal {
        row("08-escrow", "_reachp_1((uint256,bool))", abi.encode(0, true), 0, decide);
        row("08-escrow", "_reachp_1((uint256,bool))", abi.encode(0, false), 0, decide);
        row("08-escrow", "_reachp_2((uint256))", abi.encode(0), 0, recover);
    }

    function table() internal override {
        start(bob);
        all(HOST, NOBODY);
        // The first word of a step is the time of the state it was made for.
        row("08-escrow", "_reachp_1((uint256,bool))", abi.encode(block.number + 1, true), 0, NOBODY);
        row("08-escrow", "_reachp_1((uint256,bool))", abi.encode(read("_reachCurrentTime()"), true), 0, HOST);
        vm.roll(block.number + 10);
        all(NOBODY, HOST);
        start(bob);
        go(host, 0, "_reachp_1((uint256,bool))", abi.encode(0, true));
        all(NOBODY, NOBODY);
        vm.roll(block.number + 10);
        all(NOBODY, NOBODY);
        // The buyer can also be the seller.
        start(host);
        all(HOST, NOBODY);
    }
}

contract AuctionAuthority is Authority {
    function all(uint256 n, uint256 bid, uint256 close) internal {
        row("09-auction", "Bidder_bid(uint256)", abi.encode(n), n, bid);
        row("09-auction", "_reachp_2((uint256,(uint256)))", abi.encode(0, n), n, bid);
        row("09-auction", "_reachp_3((uint256))", abi.encode(0), 0, close);
    }

    function table() internal override {
        begin("09-auction", 0, abi.encode(0, 5, block.number + 10));
        all(6, ANYONE, NOBODY);
        all(5, NOBODY, NOBODY);
        go(alice, 6, "Bidder_bid(uint256)", abi.encode(6));
        all(6, NOBODY, NOBODY);
        vm.roll(block.number + 10);
        // F5: nobody but the seller can close.
        all(7, NOBODY, HOST);
        go(host, 0, "_reachp_3((uint256))", abi.encode(0));
        all(7, NOBODY, NOBODY);
    }
}

contract MultisigAuthority is Authority {
    string constant raw = "_reachp_2((uint256,(uint8,(uint256),(uint256,address,uint256),(address,uint256))))";
    uint256 constant OWNERS = ALICE | BOB | CAROL;

    function approval(uint256 id, address to, uint256 n, uint256 allowed) internal {
        row("10-multisig-treasury", "Owner_approve(uint256,address,uint256)", abi.encode(id, to, n), 0, allowed);
        row("10-multisig-treasury", raw, abi.encode(0, 1, 0, id, to, n, payee, 0), 0, allowed);
    }

    function all(uint256 id, uint256 n, uint256 approve) internal {
        row("10-multisig-treasury", "Anyone_deposit(uint256)", abi.encode(5), 5, ANYONE);
        row("10-multisig-treasury", "Owner_propose(address,uint256)", abi.encode(payee, 5), 0, OWNERS);
        row("10-multisig-treasury", "_reachp_2((uint256,(uint8,(uint256),(uint256,address,uint256),(address,uint256))))", abi.encode(0, 0, 5, 0, payee, 0, payee, 0), 5, ANYONE);
        row("10-multisig-treasury", raw, abi.encode(0, 2, 0, 0, payee, 0, payee, 5), 0, OWNERS);
        approval(id, payee, n, approve);
    }

    // Nobody can approve anything but the current proposal.
    function others(uint256 id, uint256 n) internal {
        approval(id - 1, payee, n, NOBODY);
        approval(id + 1, payee, n, NOBODY);
        approval(id, alice, n, NOBODY);
        approval(id, payee, n - 1, NOBODY);
        approval(id, payee, n + 1, NOBODY);
    }

    function table() internal override {
        begin("10-multisig-treasury", 0, abi.encode(0, alice, bob, carol));
        go(host, 100, "Anyone_deposit(uint256)", abi.encode(100));
        // Approving nothing pays nothing.
        all(0, 0, OWNERS);
        go(alice, 0, "Owner_propose(address,uint256)", abi.encode(payee, 60));
        all(1, 60, BOB | CAROL);
        others(1, 60);
        go(carol, 0, "Owner_propose(address,uint256)", abi.encode(payee, 60));
        all(2, 60, ALICE | BOB);
        others(2, 60);
        go(bob, 0, "Owner_approve(uint256,address,uint256)", abi.encode(2, payee, 60));
        go(alice, 0, "Owner_propose(address,uint256)", abi.encode(payee, 41));
        all(3, 41, NOBODY);
    }
}

contract GranaryAuthority is Authority {
    string constant raw = "_reachp_2((uint256,(uint8,(uint256),bool,bool)))";

    function all(uint256 join, uint256 take) internal {
        row("11-village-granary", "Villager_join()", "", 0, join);
        row("11-village-granary", "Villager_donate(uint256)", abi.encode(5), 5, ANYONE);
        row("11-village-granary", "Villager_takeRation()", "", 0, take);
        row("11-village-granary", "_reachp_2((uint256,(uint8,(uint256),bool,bool)))", abi.encode(0, 0, 5, false, false), 5, ANYONE);
        row("11-village-granary", raw, abi.encode(0, 1, 0, false, false), 0, join);
        row("11-village-granary", raw, abi.encode(0, 2, 0, false, false), 0, take);
    }

    function table() internal override {
        begin("11-village-granary", 0, abi.encode(0));
        all(ANYONE, NOBODY);
        go(alice, 0, "Villager_join()", "");
        go(carol, 100, "Villager_donate(uint256)", abi.encode(100));
        all(HOST | BOB | CAROL, ALICE);
        go(alice, 0, "Villager_takeRation()", "");
        // Neither a second ration nor joining again.
        all(HOST | BOB | CAROL, NOBODY);
    }
}

contract CoordinationAuthority is Authority {
    string constant raw = "_reachp_2((uint256,(uint8,bool,bool,bool)))";

    function start() internal {
        begin("12-agent-coordination", 20, abi.encode(0, alice, bob, 10, block.number + 10));
    }

    function all(uint256 accept, uint256 execute, uint256 cancel, uint256 expire) internal {
        row("12-agent-coordination", "Worker_accept()", "", 0, accept);
        row("12-agent-coordination", "Agent_execute()", "", 0, execute);
        row("12-agent-coordination", "Agent_cancel()", "", 0, cancel);
        row("12-agent-coordination", "_reachp_2((uint256,(uint8,bool,bool,bool)))", abi.encode(0, 2, false, false, false), 0, accept);
        row("12-agent-coordination", raw, abi.encode(0, 1, false, false, false), 0, execute);
        row("12-agent-coordination", raw, abi.encode(0, 0, false, false, false), 0, cancel);
        row("12-agent-coordination", "_reachp_3((uint256))", abi.encode(0), 0, expire);
    }

    function table() internal override {
        start();
        all(ALICE | BOB, NOBODY, HOST, NOBODY);
        go(alice, 0, "Worker_accept()", "");
        all(ALICE | BOB, NOBODY, HOST, NOBODY);
        uint256 id = vm.snapshotState();
        go(host, 0, "Agent_cancel()", "");
        all(NOBODY, NOBODY, NOBODY, NOBODY);
        vm.revertToState(id);
        go(bob, 0, "Worker_accept()", "");
        all(ALICE | BOB, ANYONE, NOBODY, NOBODY);
        id = vm.snapshotState();
        go(carol, 0, "Agent_execute()", "");
        all(NOBODY, NOBODY, NOBODY, NOBODY);
        vm.revertToState(id);
        vm.roll(block.number + 10);
        all(NOBODY, NOBODY, NOBODY, HOST);
        go(host, 0, "_reachp_3((uint256))", abi.encode(0));
        all(NOBODY, NOBODY, NOBODY, NOBODY);
    }
}

contract VaultAuthority is Authority, VaultHost {
    string constant raw = "_reachp_2((uint256,(uint8,(uint256),(uint256))))";

    function all(uint256 n, uint256 allowed) internal {
        row("13-token-vault", "Saver_deposit(uint256)", abi.encode(n), 0, ANYONE);
        row("13-token-vault", "Saver_withdraw(uint256)", abi.encode(n), 0, allowed);
        row("13-token-vault", "_reachp_2((uint256,(uint8,(uint256),(uint256))))", abi.encode(0, 0, n, 0), 0, ANYONE);
        row("13-token-vault", raw, abi.encode(0, 1, 0, n), 0, allowed);
    }

    function table() internal override {
        openVault(TestToken.Kind.Plain);
        level = "13-token-vault";
        all(5, NOBODY);
        go(alice, 0, "Saver_deposit(uint256)", abi.encode(10));
        go(bob, 0, "Saver_deposit(uint256)", abi.encode(5));
        // The deployer has no power over the accounts.
        all(5, ALICE | BOB);
        all(10, ALICE);
        all(11, NOBODY);
        go(alice, 0, "Saver_withdraw(uint256)", abi.encode(10));
        all(5, BOB);
    }
}

contract PullAuctionAuthority is Authority {
    string constant raw = "_reachp_2((uint256,(uint8,bool,bool,(uint256))))";

    function all(uint256 n, uint256 bid, uint256 close) internal {
        row("14-pull-auction", "Bidder_bid(uint256)", abi.encode(n), n, bid);
        row("14-pull-auction", "Anyone_close()", "", 0, close);
        // Whoever is owed nothing collects nothing.
        row("14-pull-auction", "Anyone_collect()", "", 0, ANYONE);
        row("14-pull-auction", "_reachp_2((uint256,(uint8,bool,bool,(uint256))))", abi.encode(0, 0, false, false, 0), 0, close);
        row("14-pull-auction", raw, abi.encode(0, 1, false, false, 0), 0, ANYONE);
        row("14-pull-auction", raw, abi.encode(0, 2, false, false, n), n, bid);
    }

    function table() internal override {
        begin("14-pull-auction", 0, abi.encode(0, 5, block.number + 10));
        all(6, ANYONE, NOBODY);
        all(5, NOBODY, NOBODY);
        go(alice, 6, "Bidder_bid(uint256)", abi.encode(6));
        all(6, NOBODY, NOBODY);
        all(7, ANYONE, NOBODY);
        vm.roll(block.number + 10);
        // Unlike in level 09, anyone can close.
        all(7, NOBODY, ANYONE);
        go(carol, 0, "Anyone_close()", "");
        all(7, NOBODY, NOBODY);
    }
}

contract TreasuryAuthority is Authority {
    function all(uint256 n, uint256 spend) internal {
        row("merchant-treasury", "Customer_pay(uint256)", abi.encode(n), n, ANYONE);
        row("merchant-treasury", "Owner_spend(uint256)", abi.encode(n), 0, spend);
        row("merchant-treasury", "_reachp_2((uint256,(uint8,(uint256),(uint256))))", abi.encode(0, 0, n, 0), n, ANYONE);
        row("merchant-treasury", "_reachp_2((uint256,(uint8,(uint256),(uint256))))", abi.encode(0, 1, 0, n), 0, spend);
        // There is no third function behind the numbered step.
        row("merchant-treasury", "_reachp_2((uint256,(uint8,(uint256),(uint256))))", abi.encode(0, 2, n, n), 0, NOBODY);
    }

    function table() internal override {
        begin("merchant-treasury", 0, abi.encode(0));
        all(0, HOST);
        all(1, NOBODY);
        go(alice, 100, "Customer_pay(uint256)", abi.encode(100));
        all(100, HOST);
        all(101, NOBODY);
    }
}
