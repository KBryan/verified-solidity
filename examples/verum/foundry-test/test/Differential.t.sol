// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.26;

import "./Scenarios.sol";

// Runs random sequences of calls on a generated contract and its hand-written
// reference. After each call they must agree on whether it was accepted, what
// it returned, who was paid, and what the contract holds.
//
// Agreement is evidence, not proof: a misreading shared by both goes unnoticed.

abstract contract Differential is Pair {
    // How often each function was accepted, so that agreeing to refuse
    // everything does not pass.
    mapping(string => uint256) accepted;
    uint256 held;

    function start(uint256 r) internal virtual returns (bool);
    function act(uint256 r) internal virtual;
    function functions() internal pure virtual returns (string[] memory);

    function longest() internal pure virtual returns (uint256) {
        return 16;
    }

    function sequence(uint256 seed) internal {
        held = 0;
        if (!start(uint256(keccak256(abi.encode(seed, "start"))))) return;
        for (uint256 i = 0; i < longest(); i++) {
            act(uint256(keccak256(abi.encode(seed, i))));
        }
    }

    function testFuzz_agrees(uint256 seed) public {
        sequence(seed);
    }

    function test_every_function_is_accepted() public {
        for (uint256 seed = 0; seed < 64; seed++) sequence(seed);
        string[] memory names = functions();
        for (uint256 i = 0; i < names.length; i++) {
            require(accepted[names[i]] > 0, string.concat("never accepted: ", names[i]));
        }
    }

    // `answers`: the reference returns something to compare. A call without an
    // answer returns nothing from the reference and `false` from Verum.
    function both(string memory name, address who, uint256 value, bytes memory g, bytes memory r, bool answers)
        internal
        returns (bool)
    {
        Outcome memory x = run(app, who, value, g);
        Outcome memory y = run(ref, who, value, r);
        require(x.ok == y.ok, string.concat(name, x.ok ? ": only Verum accepts" : ": only Verum refuses"));
        for (uint256 i = 0; i < 5; i++) {
            require(x.paid[i] == y.paid[i], string.concat(name, ": someone is paid differently"));
        }
        require(app.balance == ref.balance, string.concat(name, ": the contracts hold different amounts"));
        held = app.balance;
        if (!x.ok) return false;
        if (answers) require(word(x.ret) == word(y.ret), string.concat(name, ": different answers"));
        accepted[name]++;
        return true;
    }

    function read(string memory g, string memory r) internal {
        (bool okG, bytes memory a) = app.call(abi.encodeWithSignature(g));
        (bool okR, bytes memory b) = ref.call(abi.encodeWithSignature(r));
        require(okG == okR && (!okG || word(a) == word(b)), "a view differs");
    }

    // Slices of the random word, so that choices are independent.
    function pick(uint256 r, uint256 at, uint256 n) internal pure returns (uint256) {
        return (r >> (8 * at)) % 256 % n;
    }

    function someone(uint256 r) internal view returns (address) {
        return watched[pick(r, 0, 4)];
    }

    // Amounts near the limits that matter; a uniform one is nearly always huge.
    function amount(uint256 r, uint256 limit) internal pure returns (uint256) {
        uint256 k = pick(r, 1, 10);
        unchecked {
            if (k == 0) return 0;
            if (k == 1) return 1;
            if (k == 2) return limit;
            if (k == 3) return limit + 1;
            if (k == 4) return limit - 1;
            if (k == 5) return type(uint256).max;
            if (k == 6) return limit / 2;
        }
        return pick(r, 2, 100);
    }

    // Usually what is due; sometimes one wei off.
    function payment(uint256 r, uint256 due) internal pure returns (uint256) {
        uint256 k = pick(r, 3, 12);
        // What nobody can own; the call is refused with nothing sent.
        if (due > 1e30) return 0;
        if (k == 0) return due + 1;
        if (k == 1 && due > 0) return due - 1;
        return due;
    }

    function wait(uint256 r) internal {
        if (pick(r, 4, 3) == 0) vm.roll(block.number + pick(r, 5, 4));
    }

    function list(string memory a) internal pure returns (string[] memory l) {
        l = new string[](1);
        l[0] = a;
    }

    function list(string memory a, string memory b) internal pure returns (string[] memory l) {
        l = new string[](2);
        (l[0], l[1]) = (a, b);
    }

    function list(string memory a, string memory b, string memory c) internal pure returns (string[] memory l) {
        l = new string[](3);
        (l[0], l[1], l[2]) = (a, b, c);
    }

    function list(string memory a, string memory b, string memory c, string memory d)
        internal
        pure
        returns (string[] memory l)
    {
        l = new string[](4);
        (l[0], l[1], l[2], l[3]) = (a, b, c, d);
    }
}

contract HelloDifferential is Differential {
    function functions() internal pure override returns (string[] memory) {
        return list("wave");
    }

    function start(uint256) internal override returns (bool) {
        return open("01-hello", 0, abi.encode(0), type(RefHello).creationCode);
    }

    function act(uint256 r) internal override {
        read("Hello_greeting()", "greeting()");
        if (pick(r, 6, 4) > 0) return;
        both(
            "wave",
            someone(r),
            payment(r, 0),
            abi.encodeWithSignature("Guest_wave()"),
            abi.encodeCall(RefHello.wave, ()),
            true
        );
    }
}

contract CalculatorDifferential is Differential {
    function functions() internal pure override returns (string[] memory) {
        return list("average", "divide");
    }

    function start(uint256) internal override returns (bool) {
        return open("02-calculator", 0, abi.encode(0), type(RefCalculator).creationCode);
    }

    function act(uint256 r) internal override {
        uint256 a = amount(r, type(uint256).max - 1);
        uint256 b = amount(r >> 64, a);
        if (pick(r, 6, 2) == 0) {
            both(
                "average",
                someone(r),
                payment(r, 0),
                abi.encodeWithSignature("Calc_average(uint256,uint256)", a, b),
                abi.encodeCall(RefCalculator.average, (a, b)),
                true
            );
        } else {
            both(
                "divide",
                someone(r),
                payment(r, 0),
                abi.encodeWithSignature("Calc_divide(uint256,uint256)", a, b),
                abi.encodeCall(RefCalculator.divide, (a, b)),
                true
            );
        }
    }
}

contract HealthDifferential is Differential {
    function functions() internal pure override returns (string[] memory) {
        return list("hit", "drink");
    }

    function start(uint256) internal override returns (bool) {
        return open("03-health", 0, abi.encode(0), type(RefHealth).creationCode);
    }

    function act(uint256 r) internal override {
        uint256 n = amount(r, 100);
        if (pick(r, 6, 2) == 0) {
            both(
                "hit",
                someone(r),
                payment(r, 0),
                abi.encodeWithSignature("Player_hit(uint256)", n),
                abi.encodeCall(RefHealth.hit, (n)),
                true
            );
        } else {
            both(
                "drink",
                someone(r),
                payment(r, 0),
                abi.encodeWithSignature("Player_drink(uint256)", n),
                abi.encodeCall(RefHealth.drink, (n)),
                true
            );
        }
    }
}

contract InventoryDifferential is Differential {
    function functions() internal pure override returns (string[] memory) {
        return list("takePotion", "takeSword", "use");
    }

    function start(uint256) internal override returns (bool) {
        return open("04-inventory", 0, abi.encode(0), type(RefInventory).creationCode);
    }

    function act(uint256 r) internal override {
        uint256 n = pick(r, 7, 2) == 0 ? pick(r, 8, 4) : amount(r, 100);
        uint256 k = pick(r, 6, 6);
        if (k == 0) {
            both(
                "takePotion",
                someone(r),
                payment(r, 0),
                abi.encodeWithSignature("Player_takePotion(uint256)", n),
                abi.encodeCall(RefInventory.takePotion, (n)),
                false
            );
        } else if (k == 1) {
            both(
                "takeSword",
                someone(r),
                payment(r, 0),
                abi.encodeWithSignature("Player_takeSword(uint256)", n),
                abi.encodeCall(RefInventory.takeSword, (n)),
                false
            );
        } else {
            both(
                "use",
                someone(r),
                payment(r, 0),
                abi.encodeWithSignature("Player_use()"),
                abi.encodeCall(RefInventory.use, ()),
                true
            );
        }
    }
}

// Levels 05 and 06 differ only in what is committed to.
abstract contract CommittedDifferential is Differential {
    uint256 constant salt = 777;
    uint256 secret;
    uint256 stake;

    function level() internal pure virtual returns (string memory);
    function refCode() internal pure virtual returns (bytes memory);
    function playCall(uint256 v) internal pure virtual returns (bytes memory g, bytes memory r);
    function openCall(uint256 s, uint256 v) internal pure virtual returns (bytes memory g, bytes memory r);
    function choices() internal pure virtual returns (uint256);

    function functions() internal pure override returns (string[] memory) {
        return list("play", "open", "noPlay", "noOpen");
    }

    function start(uint256 r) internal override returns (bool) {
        secret = pick(r, 6, choices());
        stake = pick(r, 7, 8) == 0 ? type(uint256).max / 2 + pick(r, 8, 2) : pick(r, 8, 50);
        uint256 c = uint256(keccak256(abi.encode(salt, secret)));
        // Usually in order and close, so that both can pass; sometimes neither.
        uint256 d1 = block.number + pick(r, 9, 8);
        uint256 d2 = pick(r, 12, 6) == 0 ? block.number + pick(r, 10, 10) : d1 + 1 + pick(r, 10, 5);
        uint256 value = pick(r, 11, 8) == 0 && stake > 0 ? stake - 1 : stake;
        return open(
            level(),
            value,
            abi.encode(0, c, stake, d1, d2),
            abi.encodePacked(refCode(), abi.encode(c, stake, d1, d2))
        );
    }

    function act(uint256 r) internal override {
        wait(r);
        uint256 k = pick(r, 6, 6);
        (bytes memory g, bytes memory f) = playCall(pick(r, 7, choices()));
        if (k < 2) {
            both("play", someone(r), stake > 1e30 ? 0 : payment(r, stake), g, f, false);
        } else if (k < 4) {
            (g, f) = openCall(pick(r, 8, 6) == 0 ? 1 : salt, pick(r, 9, 3) == 0 ? pick(r, 7, choices()) : secret);
            both("open", pick(r, 10, 2) == 0 ? someone(r) : host, payment(r, 0), g, f, false);
        } else if (k == 4) {
            g = abi.encodeWithSignature("_reachp_2((uint256))", 0);
            both("noPlay", someone(r), payment(r, 0), g, abi.encodeCall(RefCommitted.noPlay, ()), false);
        } else {
            g = abi.encodeWithSignature("_reachp_4((uint256))", 0);
            both("noOpen", someone(r), payment(r, 0), g, abi.encodeCall(RefCommitted.noOpen, ()), false);
        }
    }
}

contract CoinTossDifferential is CommittedDifferential {
    function level() internal pure override returns (string memory) {
        return "05-coin-toss";
    }

    function refCode() internal pure override returns (bytes memory) {
        return type(RefCoinToss).creationCode;
    }

    function choices() internal pure override returns (uint256) {
        return 2;
    }

    function playCall(uint256 v) internal pure override returns (bytes memory, bytes memory) {
        return (
            abi.encodeWithSignature("_reachp_1((uint256,bool))", 0, v == 1), abi.encodeCall(RefCoinToss.play, (v == 1))
        );
    }

    function openCall(uint256 s, uint256 v) internal pure override returns (bytes memory, bytes memory) {
        return (
            abi.encodeWithSignature("_reachp_3((uint256,uint256,bool))", 0, s, v == 1),
            abi.encodeCall(RefCoinToss.open, (s, v == 1))
        );
    }
}

contract RpsDifferential is CommittedDifferential {
    function level() internal pure override returns (string memory) {
        return "06-rock-paper-scissors";
    }

    function refCode() internal pure override returns (bytes memory) {
        return type(RefRps).creationCode;
    }

    // 3 is not a hand, for either player.
    function choices() internal pure override returns (uint256) {
        return 4;
    }

    function playCall(uint256 v) internal pure override returns (bytes memory, bytes memory) {
        return (abi.encodeWithSignature("_reachp_1((uint256,uint256))", 0, v), abi.encodeCall(RefRps.play, (v)));
    }

    function openCall(uint256 s, uint256 v) internal pure override returns (bytes memory, bytes memory) {
        return (
            abi.encodeWithSignature("_reachp_3((uint256,uint256,uint256))", 0, s, v), abi.encodeCall(RefRps.open, (s, v))
        );
    }
}

contract ShopDifferential is Differential {
    uint256 price;
    uint256 left;

    function functions() internal pure override returns (string[] memory) {
        return list("buy");
    }

    function start(uint256 r) internal override returns (bool) {
        price = pick(r, 6, 8) == 0 ? type(uint256).max / 7 : pick(r, 7, 6);
        left = pick(r, 8, 12);
        return open(
            "07-merchant-shop",
            0,
            abi.encode(0, price, left),
            abi.encodePacked(type(RefShop).creationCode, abi.encode(price, left))
        );
    }

    function act(uint256 r) internal override {
        read("Shop_price()", "price()");
        read("Shop_stock()", "stock()");
        uint256 q = amount(r, left);
        uint256 due;
        unchecked {
            due = q * price;
        }
        address who = someone(r);
        vm.recordLogs();
        bool ok = both(
            "buy",
            who,
            payment(r, due),
            abi.encodeWithSignature("Customer_buy(uint256)", q),
            abi.encodeCall(RefShop.buy, (q)),
            true
        );
        // Both emit the same sale; the generated contract also logs its steps.
        Vm.Log[] memory logs = vm.getRecordedLogs();
        uint256 g;
        uint256 f;
        for (uint256 i = 0; i < logs.length; i++) {
            if (logs[i].topics[0] == keccak256("Log_sold(address,uint256)") && logs[i].emitter == app) g++;
            else if (logs[i].topics[0] == RefShop.sold.selector && logs[i].emitter == ref) f++;
            else continue;
            (address buyer, uint256 n) = abi.decode(logs[i].data, (address, uint256));
            require(buyer == who && n == q, "the sale is logged wrongly");
        }
        require(g == f && g == (ok ? 1 : 0), "one event for each sale");
        if (ok) left -= q;
    }
}

contract EscrowDifferential is Differential {
    function functions() internal pure override returns (string[] memory) {
        return list("decide", "recover");
    }

    function start(uint256 r) internal override returns (bool) {
        // The buyer can also be the seller.
        address seller = watched[pick(r, 6, 5)];
        uint256 n = pick(r, 7, 50);
        uint256 d = block.number + pick(r, 8, 12);
        return open(
            "08-escrow",
            pick(r, 9, 8) == 0 ? n + 1 : n,
            abi.encode(0, seller, n, d),
            abi.encodePacked(type(RefEscrow).creationCode, abi.encode(seller, n, d))
        );
    }

    function act(uint256 r) internal override {
        wait(r);
        if (pick(r, 6, 3) > 0) {
            bool approved = pick(r, 7, 2) == 0;
            both(
                "decide",
                someone(r),
                payment(r, 0),
                abi.encodeWithSignature("_reachp_1((uint256,bool))", 0, approved),
                abi.encodeCall(RefEscrow.decide, (approved)),
                false
            );
        } else {
            both(
                "recover",
                someone(r),
                payment(r, 0),
                abi.encodeWithSignature("_reachp_2((uint256))", 0),
                abi.encodeCall(RefEscrow.recover, ()),
                false
            );
        }
    }
}

contract AuctionDifferential is Differential {
    function functions() internal pure override returns (string[] memory) {
        return list("bid", "close");
    }

    function start(uint256 r) internal override returns (bool) {
        uint256 reserve = pick(r, 6, 20);
        uint256 d = block.number + pick(r, 7, 20);
        held = reserve;
        return open(
            "09-auction",
            0,
            abi.encode(0, reserve, d),
            abi.encodePacked(type(RefAuction).creationCode, abi.encode(reserve, d))
        );
    }

    function act(uint256 r) internal override {
        wait(r);
        if (pick(r, 6, 4) > 0) {
            uint256 n = amount(r, held);
            both(
                "bid",
                someone(r),
                payment(r, n),
                abi.encodeWithSignature("Bidder_bid(uint256)", n),
                abi.encodeCall(RefAuction.bid, (n)),
                false
            );
        } else {
            both(
                "close",
                someone(r),
                payment(r, 0),
                abi.encodeWithSignature("_reachp_3((uint256))", 0),
                abi.encodeCall(RefAuction.close, ()),
                false
            );
        }
    }
}

contract MultisigDifferential is Differential {
    function functions() internal pure override returns (string[] memory) {
        return list("deposit", "propose", "approve");
    }

    function start(uint256 r) internal override returns (bool) {
        address b = pick(r, 6, 10) == 0 ? alice : bob;
        return open(
            "10-multisig-treasury",
            0,
            abi.encode(0, alice, b, carol),
            abi.encodePacked(type(RefMultisig).creationCode, abi.encode(alice, b, carol))
        );
    }

    function act(uint256 r) internal override {
        uint256 k = pick(r, 6, 3);
        uint256 n = amount(r, held);
        if (k == 0) {
            both(
                "deposit",
                someone(r),
                payment(r, n),
                abi.encodeWithSignature("Anyone_deposit(uint256)", n),
                abi.encodeCall(RefMultisig.deposit, (n)),
                true
            );
        } else if (k == 1) {
            address to = watched[pick(r, 7, 5)];
            both(
                "propose",
                someone(r),
                payment(r, 0),
                abi.encodeWithSignature("Owner_propose(address,uint256)", to, n),
                abi.encodeCall(RefMultisig.propose, (to, n)),
                true
            );
        } else {
            // Usually the current proposal; sometimes one part of it is wrong.
            RefMultisig m = RefMultisig(ref);
            (uint256 id, address to, uint256 value) = (m.count(), m.payee(), m.amount());
            uint256 wrong = pick(r, 7, 8);
            unchecked {
                if (wrong == 0) id--;
                if (wrong == 1) id++;
                if (wrong == 2) to = watched[pick(r, 8, 5)];
                if (wrong == 3) value = n;
            }
            both(
                "approve",
                someone(r),
                payment(r, 0),
                abi.encodeWithSignature("Owner_approve(uint256,address,uint256)", id, to, value),
                abi.encodeCall(RefMultisig.approve, (id, to, value)),
                true
            );
        }
    }
}

contract GranaryDifferential is Differential {
    function functions() internal pure override returns (string[] memory) {
        return list("join", "donate", "takeRation");
    }

    function start(uint256) internal override returns (bool) {
        return open("11-village-granary", 0, abi.encode(0), type(RefGranary).creationCode);
    }

    function act(uint256 r) internal override {
        uint256 k = pick(r, 6, 3);
        if (k == 0) {
            both(
                "join",
                someone(r),
                payment(r, 0),
                abi.encodeWithSignature("Villager_join()"),
                abi.encodeCall(RefGranary.join, ()),
                true
            );
        } else if (k == 1) {
            uint256 n = amount(r, held);
            both(
                "donate",
                someone(r),
                payment(r, n),
                abi.encodeWithSignature("Villager_donate(uint256)", n),
                abi.encodeCall(RefGranary.donate, (n)),
                true
            );
        } else {
            both(
                "takeRation",
                someone(r),
                payment(r, 0),
                abi.encodeWithSignature("Villager_takeRation()"),
                abi.encodeCall(RefGranary.takeRation, ()),
                true
            );
        }
    }
}

contract CoordinationDifferential is Differential {
    function functions() internal pure override returns (string[] memory) {
        return list("accept", "execute", "cancel", "expire");
    }

    function start(uint256 r) internal override returns (bool) {
        // The proposer can also be a worker; one worker cannot be both.
        address first = pick(r, 6, 4) == 0 ? host : alice;
        address second = pick(r, 7, 10) == 0 ? first : bob;
        uint256 share = pick(r, 8, 50);
        uint256 d = block.number + pick(r, 9, 20);
        return open(
            "12-agent-coordination",
            pick(r, 10, 10) == 0 ? 2 * share + 1 : 2 * share,
            abi.encode(0, first, second, share, d),
            abi.encodePacked(type(RefCoordination).creationCode, abi.encode(first, second, share, d))
        );
    }

    function act(uint256 r) internal override {
        wait(r);
        uint256 k = pick(r, 6, 10);
        address who = someone(r);
        uint256 v = payment(r, 0);
        if (k < 6) {
            both(
                "accept",
                who,
                v,
                abi.encodeWithSignature("Worker_accept()"),
                abi.encodeCall(RefCoordination.accept, ()),
                true
            );
        } else if (k < 8) {
            both(
                "execute",
                who,
                v,
                abi.encodeWithSignature("Agent_execute()"),
                abi.encodeCall(RefCoordination.execute, ()),
                false
            );
        } else if (k == 8) {
            both(
                "cancel",
                who,
                v,
                abi.encodeWithSignature("Agent_cancel()"),
                abi.encodeCall(RefCoordination.cancel, ()),
                false
            );
        } else {
            both(
                "expire",
                who,
                v,
                abi.encodeWithSignature("_reachp_3((uint256))", 0),
                abi.encodeCall(RefCoordination.expire, ()),
                false
            );
        }
    }
}

contract VaultDifferential is Differential, VaultHost {
    // Each contract has a token of its own, so that all balances can be compared.
    TestToken refToken;
    uint256 total;
    // Whether the deployer owns enough to fill the vault.
    bool rich;

    function functions() internal pure override returns (string[] memory) {
        return list("deposit", "withdraw", "deposit into a vault that is nearly full");
    }

    function start(uint256 r) internal override returns (bool) {
        token = new TestToken(TestToken.Kind.Plain);
        refToken = new TestToken(TestToken.Kind.Plain);
        total = 0;
        open("13-token-vault", 0, abi.encode(0, token), abi.encodePacked(type(RefVault).creationCode, abi.encode(refToken)));
        rich = pick(r, 0, 4) == 0;
        for (uint256 i = 0; i < 3; i++) {
            uint256 n = i == 0 && rich ? type(uint256).max : 1000;
            fund(token, watched[i], n, app);
            fund(refToken, watched[i], n, ref);
        }
        return true;
    }

    // The accounts are the same in both, and add up to what is held.
    function same(address who, bool moved, bytes32 topic, bytes32 refTopic, uint256 n) internal {
        Vm.Log[] memory logs = vm.getRecordedLogs();
        uint256 seen;
        for (uint256 i = 0; i < logs.length; i++) {
            bool ours = logs[i].emitter == app && logs[i].topics[0] == topic;
            if (!ours && !(logs[i].emitter == ref && logs[i].topics[0] == refTopic)) continue;
            require(keccak256(logs[i].data) == keccak256(abi.encode(who, n)), "logged wrongly");
            seen += ours ? 1 : 16;
        }
        require(seen == (moved ? 17 : 0), "one event for each step");
        uint256 sum;
        for (uint256 i = 0; i < 5; i++) {
            uint256 s = saved(watched[i]);
            require(s == RefVault(ref).balanceOf(watched[i]), "a different account");
            require(token.balanceOf(watched[i]) == refToken.balanceOf(watched[i]), "someone has other tokens");
            sum += s;
        }
        require(sum == total && token.balanceOf(app) == sum && refToken.balanceOf(ref) == sum, "the sum");
    }

    function act(uint256 r) internal override {
        address who = someone(r);
        vm.recordLogs();
        if (pick(r, 6, 2) == 0) {
            bool full = rich && pick(r, 7, 3) > 0;
            uint256 n = amount(r, full ? type(uint256).max - 1 - total : 1000);
            bool ok = both(
                "deposit", who, payment(r, 0), deposit(n), abi.encodeCall(RefVault.deposit, (n)), true
            );
            if (ok) total += n;
            if (ok && total > type(uint256).max - 2000) accepted["deposit into a vault that is nearly full"]++;
            same(who, ok, keccak256("Log_deposited(address,uint256)"), RefVault.deposited.selector, n);
        } else {
            uint256 n = amount(r, saved(who));
            bool ok = both(
                "withdraw", who, payment(r, 0), withdraw(n), abi.encodeCall(RefVault.withdraw, (n)), true
            );
            if (ok) total -= n;
            same(who, ok, keccak256("Log_withdrew(address,uint256)"), RefVault.withdrew.selector, n);
        }
    }
}

contract PullAuctionDifferential is Differential {
    uint256 highest;

    function functions() internal pure override returns (string[] memory) {
        return list("bid", "close", "collect", "collect something");
    }

    function start(uint256 r) internal override returns (bool) {
        highest = pick(r, 6, 20);
        uint256 d = block.number + pick(r, 7, 20);
        return open(
            "14-pull-auction",
            0,
            abi.encode(0, highest, d),
            abi.encodePacked(type(RefPullAuction).creationCode, abi.encode(highest, d))
        );
    }

    function act(uint256 r) internal override {
        wait(r);
        address who = someone(r);
        uint256 k = pick(r, 6, 8);
        if (k > 3) {
            uint256 n = amount(r, highest);
            if (
                both(
                    "bid",
                    who,
                    payment(r, n),
                    abi.encodeWithSignature("Bidder_bid(uint256)", n),
                    abi.encodeCall(RefPullAuction.bid, (n)),
                    false
                )
            ) highest = n;
        } else if (k > 0) {
            uint256 before = app.balance;
            bool ok = both(
                "collect",
                who,
                payment(r, 0),
                abi.encodeWithSignature("Anyone_collect()"),
                abi.encodeCall(RefPullAuction.collect, ()),
                true
            );
            if (ok && app.balance < before) accepted["collect something"]++;
        } else {
            both(
                "close",
                who,
                payment(r, 0),
                abi.encodeWithSignature("Anyone_close()"),
                abi.encodeCall(RefPullAuction.close, ()),
                false
            );
        }
        for (uint256 i = 0; i < 4; i++) {
            (bool ok, bytes memory owed) = app.call(abi.encodeWithSignature("Auction_owed(address)", watched[i]));
            require(ok && word(owed) == RefPullAuction(ref).owed(watched[i]), "someone is owed a different amount");
        }
    }
}

contract TreasuryDifferential is Differential {
    function functions() internal pure override returns (string[] memory) {
        return list("pay", "spend");
    }

    function longest() internal pure override returns (uint256) {
        return 64;
    }

    function start(uint256) internal override returns (bool) {
        return open("merchant-treasury", 0, abi.encode(0), type(RefTreasury).creationCode);
    }

    function act(uint256 r) internal override {
        uint256 n = amount(r, held);
        if (pick(r, 6, 2) == 0) {
            both(
                "pay",
                someone(r),
                payment(r, n),
                abi.encodeWithSignature("Customer_pay(uint256)", n),
                abi.encodeCall(RefTreasury.pay, (n)),
                true
            );
        } else {
            both(
                "spend",
                pick(r, 7, 2) == 0 ? host : someone(r),
                payment(r, 0),
                abi.encodeWithSignature("Owner_spend(uint256)", n),
                abi.encodeCall(RefTreasury.spend, (n)),
                true
            );
        }
    }
}
