// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.26;

// Behavioural tests of the Verum playground. The verifier proves that funds
// are conserved and arithmetic is exact; these check what it does not: who is
// paid, who is refused, and what a caller sees.
//
// The generated struct names (T0, T3...) change when a program changes, so
// steps are called by signature. The first word of each step is the time of
// the state it expects; 0 means any.

import "./Token.sol";

interface Vm {
    function deal(address who, uint256 balance) external;
    function prank(address sender) external;
    function roll(uint256 blockNumber) external;
    function getCode(string calldata artifact) external view returns (bytes memory);
    function recordLogs() external;
    function getRecordedLogs() external returns (Log[] memory);
    function snapshotState() external returns (uint256);
    function revertToState(uint256 id) external returns (bool);

    struct Log {
        bytes32[] topics;
        bytes data;
        address emitter;
    }
}

abstract contract Playground {
    Vm constant vm = Vm(address(uint160(uint256(keccak256("hevm cheat code")))));
    address constant alice = address(0xA11CE);
    address constant bob = address(0xB0B);
    address constant carol = address(0xCA401);
    address constant host = address(0x4057);
    address app;

    function deploy(string memory name, uint256 value, bytes memory args) internal {
        bytes memory code = abi.encodePacked(vm.getCode(string.concat(name, ".sol:ReachContract")), args);
        address a;
        vm.deal(host, value);
        vm.prank(host);
        assembly {
            a := create(value, add(code, 0x20), mload(code))
        }
        require(a != address(0), "deploy");
        app = a;
    }

    function noDeploy(string memory name, uint256 value, bytes memory args) internal {
        (bool ok,) = address(this).call(abi.encodeCall(this.tryDeploy, (name, value, args)));
        require(!ok, "an illegitimate deployment was accepted");
    }

    function tryDeploy(string memory name, uint256 value, bytes memory args) external {
        deploy(name, value, args);
    }

    function attempt(address who, uint256 value, bytes memory data) internal returns (bool ok, bytes memory ret) {
        vm.deal(who, who.balance + value);
        vm.prank(who);
        (ok, ret) = app.call{value: value}(data);
        if (!ok) vm.deal(who, who.balance - value);
    }

    function yes(address who, uint256 value, bytes memory data) internal returns (uint256) {
        (bool ok, bytes memory ret) = attempt(who, value, data);
        require(ok, "a legitimate step was refused");
        return abi.decode(ret, (uint256));
    }

    function no(address who, uint256 value, bytes memory data) internal {
        (bool ok,) = attempt(who, value, data);
        require(!ok, "an illegitimate step was accepted");
    }

    function read(string memory sig) internal returns (uint256) {
        return yes(address(this), 0, abi.encodeWithSignature(sig));
    }
}

contract HelloTest is Playground {
    function test_greets_and_answers_once() public {
        deploy("01-hello", 0, abi.encode(0));
        require(read("Hello_greeting()") == uint256(bytes32("Hello, Verum")), "greeting");
        require(yes(alice, 0, abi.encodeWithSignature("Guest_wave()")) == 42, "answer");
        no(alice, 0, abi.encodeWithSignature("Guest_wave()"));
    }
}

contract CalculatorTest is Playground {
    function testFuzz_average(uint256 a, uint256 b) public {
        deploy("02-calculator", 0, abi.encode(0));
        uint256 expected = (a & b) + (a ^ b) / 2;
        require(yes(alice, 0, abi.encodeWithSignature("Calc_average(uint256,uint256)", a, b)) == expected, "average");
    }

    function test_divide() public {
        deploy("02-calculator", 0, abi.encode(0));
        require(yes(alice, 0, abi.encodeWithSignature("Calc_divide(uint256,uint256)", 7, 2)) == 3, "truncates");
        no(alice, 0, abi.encodeWithSignature("Calc_divide(uint256,uint256)", 7, 0));
    }
}

contract HealthTest is Playground {
    function testFuzz_stays_in_range(uint256 hit, uint256 drink) public {
        deploy("03-health", 0, abi.encode(0));
        uint256 hp = yes(alice, 0, abi.encodeWithSignature("Player_hit(uint256)", hit));
        require(hp == (hit >= 100 ? 0 : 100 - hit), "hit");
        uint256 healed = yes(alice, 0, abi.encodeWithSignature("Player_drink(uint256)", drink));
        require(healed == (drink >= 100 - hp ? 100 : hp + drink), "drink");
    }
}

contract InventoryTest is Playground {
    function test_a_potion_with_no_doses_does_nothing() public {
        deploy("04-inventory", 0, abi.encode(0));
        bytes memory use = abi.encodeWithSignature("Player_use()");
        yes(alice, 0, abi.encodeWithSignature("Player_takePotion(uint256)", 0));
        require(yes(alice, 0, use) == 0 && yes(alice, 0, use) == 0, "no points");
    }

    function test_items() public {
        deploy("04-inventory", 0, abi.encode(0));
        bytes memory use = abi.encodeWithSignature("Player_use()");
        require(yes(alice, 0, use) == 0, "empty");
        yes(alice, 0, abi.encodeWithSignature("Player_takePotion(uint256)", 2));
        yes(bob, 0, abi.encodeWithSignature("Player_takeSword(uint256)", 7));
        require(yes(alice, 0, use) == 10 && yes(alice, 0, use) == 10, "two doses");
        require(yes(alice, 0, use) == 0, "used up");
        require(yes(bob, 0, use) == 7 && yes(bob, 0, use) == 7, "a sword lasts");
    }
}

contract CoinTossTest is Playground {
    uint256 constant salt = 12345;

    function start(bool heads) internal {
        uint256 c = uint256(keccak256(abi.encode(salt, heads)));
        deploy("05-coin-toss", 1 ether, abi.encode(0, c, 1 ether, block.number + 10, block.number + 20));
    }

    function guess(bool g) internal pure returns (bytes memory) {
        return abi.encodeWithSignature("_reachp_1((uint256,bool))", 0, g);
    }

    function openCommit(uint256 s, bool heads) internal pure returns (bytes memory) {
        return abi.encodeWithSignature("_reachp_3((uint256,uint256,bool))", 0, s, heads);
    }

    function testFuzz_winner_takes_both(bool heads, bool g) public {
        start(heads);
        no(bob, 1 ether - 1, guess(g));
        yes(bob, 1 ether, guess(g));
        no(host, 0, openCommit(salt, !heads));
        no(host, 0, openCommit(salt + 1, heads));
        yes(host, 0, openCommit(salt, heads));
        require((g == heads ? bob : host).balance == 2 ether, "winner");
        require((g == heads ? host : bob).balance == 0, "loser");
    }

    function test_the_largest_stake() public {
        uint256 most = type(uint256).max / 2;
        deploy("05-coin-toss", most, abi.encode(0, 1, most, block.number + 10, block.number + 20));
        noDeploy("05-coin-toss", most + 1, abi.encode(0, 1, most + 1, block.number + 10, block.number + 20));
    }

    function test_the_deadlines_are_in_order() public {
        noDeploy("05-coin-toss", 5, abi.encode(0, 1, 5, block.number + 10, block.number + 9));
        noDeploy("05-coin-toss", 5, abi.encode(0, 1, 5, block.number + 10, block.number + 10));
        deploy("05-coin-toss", 5, abi.encode(0, 1, 5, block.number + 10, block.number + 11));
    }

    function test_silent_alice_forfeits() public {
        start(true);
        yes(bob, 1 ether, guess(false));
        vm.roll(block.number + 25);
        no(host, 0, openCommit(salt, true));
        yes(bob, 0, abi.encodeWithSignature("_reachp_4((uint256))", 0));
        require(bob.balance == 2 ether, "bob is paid");
    }
}

contract RpsTest is Playground {
    // Alice may commit to anything, but can only open a real hand.
    function test_alice_cannot_open_a_fourth_hand() public {
        uint256 c = uint256(keccak256(abi.encode(salt, 3)));
        deploy("06-rock-paper-scissors", 5, abi.encode(0, c, 5, block.number + 10, block.number + 20));
        yes(bob, 5, abi.encodeWithSignature("_reachp_1((uint256,uint256))", 0, 0));
        no(host, 0, abi.encodeWithSignature("_reachp_3((uint256,uint256,uint256))", 0, salt, 3));
    }

    function test_the_largest_stake() public {
        uint256 most = type(uint256).max / 2;
        deploy("06-rock-paper-scissors", most, abi.encode(0, 1, most, block.number + 10, block.number + 20));
        noDeploy("06-rock-paper-scissors", most + 1, abi.encode(0, 1, most + 1, block.number + 10, block.number + 20));
    }

    function test_the_deadlines_are_in_order() public {
        noDeploy("06-rock-paper-scissors", 5, abi.encode(0, 1, 5, block.number + 10, block.number + 9));
        noDeploy("06-rock-paper-scissors", 5, abi.encode(0, 1, 5, block.number + 10, block.number + 10));
        deploy("06-rock-paper-scissors", 5, abi.encode(0, 1, 5, block.number + 10, block.number + 11));
    }

    uint256 constant salt = 777;

    function round(uint256 a, uint256 b) internal {
        uint256 c = uint256(keccak256(abi.encode(salt, a)));
        deploy("06-rock-paper-scissors", 5, abi.encode(0, c, 5, block.number + 10, block.number + 20));
        vm.deal(bob, 0);
        yes(bob, 5, abi.encodeWithSignature("_reachp_1((uint256,uint256))", 0, b));
        yes(host, 0, abi.encodeWithSignature("_reachp_3((uint256,uint256,uint256))", 0, salt, a));
    }

    function test_every_outcome() public {
        for (uint256 a = 0; a < 3; a++) {
            for (uint256 b = 0; b < 3; b++) {
                round(a, b);
                uint256 expected = a == b ? 5 : (a == (b + 1) % 3 ? 10 : 0);
                require(host.balance == expected && bob.balance == 10 - expected, "outcome");
            }
        }
    }

    function test_a_fourth_hand_is_refused() public {
        deploy("06-rock-paper-scissors", 5, abi.encode(0, 1, 5, block.number + 10, block.number + 20));
        no(bob, 5, abi.encodeWithSignature("_reachp_1((uint256,uint256))", 0, 3));
    }
}

contract ShopTest is Playground {
    function test_sells_the_stock_and_no_more() public {
        deploy("07-merchant-shop", 0, abi.encode(0, 3, 10));
        require(read("Shop_price()") == 3 && read("Shop_stock()") == 10, "views");
        no(alice, 11, abi.encodeWithSignature("Customer_buy(uint256)", 4));
        no(alice, 33, abi.encodeWithSignature("Customer_buy(uint256)", 11));
        require(yes(alice, 12, abi.encodeWithSignature("Customer_buy(uint256)", 4)) == 6, "left");
        require(host.balance == 12 && app.balance == 0, "merchant is paid at once");
        yes(alice, 18, abi.encodeWithSignature("Customer_buy(uint256)", 6));
        no(alice, 3, abi.encodeWithSignature("Customer_buy(uint256)", 1));
    }
}

contract EscrowTest is Playground {
    function start() internal {
        deploy("08-escrow", 1 ether, abi.encode(0, bob, 1 ether, block.number + 10));
    }

    function approve(bool ok) internal pure returns (bytes memory) {
        return abi.encodeWithSignature("_reachp_1((uint256,bool))", 0, ok);
    }

    bytes constant recover = abi.encodeWithSignature("_reachp_2((uint256))", 0);

    function test_buyer_authorises_payment() public {
        start();
        no(bob, 0, approve(true));
        yes(host, 0, approve(true));
        require(bob.balance == 1 ether && app.balance == 0, "seller is paid");
    }

    function test_buyer_declines() public {
        start();
        yes(host, 0, approve(false));
        require(host.balance == 1 ether && bob.balance == 0, "buyer is refunded");
    }

    function test_deadline() public {
        start();
        no(host, 0, recover);
        vm.roll(block.number + 10);
        no(host, 0, approve(true));
        yes(host, 0, recover);
        require(host.balance == 1 ether && bob.balance == 0, "buyer recovers the deposit");
    }
}

contract AuctionTest is Playground {
    function bid(uint256 n) internal pure returns (bytes memory) {
        return abi.encodeWithSignature("Bidder_bid(uint256)", n);
    }

    function test_highest_bid_wins() public {
        deploy("09-auction", 0, abi.encode(0, 5, block.number + 10));
        no(alice, 5, bid(5));
        yes(alice, 6, bid(6));
        no(bob, 6, bid(6));
        no(bob, 6, bid(9));
        yes(bob, 9, bid(9));
        require(alice.balance == 6 && app.balance == 9, "the losing bid is returned");
        bytes memory close = abi.encodeWithSignature("_reachp_3((uint256))", 0);
        no(host, 0, close);
        vm.roll(block.number + 10);
        no(alice, 20, bid(20));
        yes(host, 0, close);
        require(host.balance == 9 && app.balance == 0, "seller is paid");
    }
}

// Outside the proof: a transfer to an account that refuses it reverts the
// whole step. An auction that pushes refunds can be blocked by its leader.
contract RefusesMoney {
    function bid(address app, uint256 n) external payable {
        (bool ok,) = app.call{value: n}(abi.encodeWithSignature("Bidder_bid(uint256)", n));
        require(ok);
    }
}

contract AuctionLimitTest is Playground {
    function test_known_limit_a_leader_that_refuses_refunds_blocks_bids() public {
        deploy("09-auction", 0, abi.encode(0, 5, block.number + 10));
        RefusesMoney griefer = new RefusesMoney();
        vm.deal(address(this), 6);
        griefer.bid{value: 6}(app, 6);
        no(bob, 100, abi.encodeWithSignature("Bidder_bid(uint256)", 100));
        vm.roll(block.number + 10);
        yes(host, 0, abi.encodeWithSignature("_reachp_3((uint256))", 0));
        require(host.balance == 6, "the auction still settles, at the low price");
    }
}

contract MultisigTest is Playground {
    address constant payee = address(0x9A7EE);

    function approve(uint256 id, uint256 n) internal pure returns (bytes memory) {
        return abi.encodeWithSignature("Owner_approve(uint256,address,uint256)", id, payee, n);
    }

    function propose(uint256 n) internal pure returns (bytes memory) {
        return abi.encodeWithSignature("Owner_propose(address,uint256)", payee, n);
    }

    function test_the_owners_are_different() public {
        noDeploy("10-multisig-treasury", 0, abi.encode(0, alice, alice, carol));
        noDeploy("10-multisig-treasury", 0, abi.encode(0, alice, bob, alice));
        noDeploy("10-multisig-treasury", 0, abi.encode(0, alice, bob, bob));
    }

    function test_two_owners_are_needed() public {
        deploy("10-multisig-treasury", 0, abi.encode(0, alice, bob, carol));
        yes(host, 100, abi.encodeWithSignature("Anyone_deposit(uint256)", 100));
        no(host, 0, propose(1));
        require(yes(alice, 0, propose(60)) == 1, "the first proposal");
        no(alice, 0, approve(1, 60));
        no(host, 0, approve(1, 60));
        no(bob, 0, approve(1, 59));
        require(yes(bob, 0, approve(1, 60)) == 40, "left");
        require(payee.balance == 60 && app.balance == 40, "paid");
        yes(carol, 0, approve(1, 60));
        require(payee.balance == 60, "a proposal is paid once");
        require(yes(carol, 0, propose(41)) == 2, "the second proposal");
        no(alice, 0, approve(2, 41));
    }
}

contract GranaryTest is Playground {
    bytes constant join = abi.encodeWithSignature("Villager_join()");
    bytes constant take = abi.encodeWithSignature("Villager_takeRation()");

    function test_one_ration_each() public {
        deploy("11-village-granary", 0, abi.encode(0));
        no(alice, 0, take);
        yes(alice, 0, join);
        no(alice, 0, join);
        yes(bob, 0, join);
        yes(carol, 100, abi.encodeWithSignature("Villager_donate(uint256)", 100));
        no(carol, 0, take);
        require(yes(alice, 0, take) == 50 && alice.balance == 50, "a half");
        no(alice, 0, take);
        no(alice, 0, join);
        require(yes(bob, 0, take) == 50 && bob.balance == 50 && app.balance == 0, "the other half");
    }
}

contract CoordinationTest is Playground {
    bytes constant accept = abi.encodeWithSignature("Worker_accept()");
    bytes constant execute = abi.encodeWithSignature("Agent_execute()");
    bytes constant cancel = abi.encodeWithSignature("Agent_cancel()");
    bytes constant expire = abi.encodeWithSignature("_reachp_3((uint256))", 0);

    function start() internal {
        deploy("12-agent-coordination", 20, abi.encode(0, alice, bob, 10, block.number + 10));
    }

    function test_the_workers_are_different() public {
        noDeploy("12-agent-coordination", 20, abi.encode(0, alice, alice, 10, block.number + 10));
    }

    function test_propose_accept_ready_execute() public {
        start();
        no(carol, 0, accept);
        no(alice, 0, execute);
        require(yes(alice, 0, accept) == 0, "not ready");
        require(yes(alice, 0, accept) == 0, "accepting twice is not two acceptances");
        require(yes(bob, 0, accept) == 1, "ready");
        no(host, 0, cancel);
        yes(carol, 0, execute);
        require(alice.balance == 10 && bob.balance == 10 && app.balance == 0, "both are paid");
        no(carol, 0, execute);
    }

    function test_cancel() public {
        start();
        yes(alice, 0, accept);
        no(alice, 0, cancel);
        yes(host, 0, cancel);
        require(host.balance == 20, "refunded");
        no(bob, 0, accept);
    }

    function test_expiry() public {
        start();
        yes(alice, 0, accept);
        no(host, 0, expire);
        vm.roll(block.number + 10);
        no(bob, 0, accept);
        yes(host, 0, expire);
        require(host.balance == 20, "refunded");
    }
}

contract TreasuryTest is Playground {
    function name() internal pure virtual returns (string memory) {
        return "merchant-treasury";
    }

    function testFuzz_never_overspends(uint96 paid, uint96 first, uint96 second) public {
        deploy(name(), 0, abi.encode(0));
        require(yes(alice, paid, abi.encodeWithSignature("Customer_pay(uint256)", paid)) == paid, "paid in");
        uint256 left = spend(first, paid);
        left = spend(second, left);
        require(app.balance == left && host.balance == paid - left, "conserved");
    }

    // Spending succeeds exactly when the treasury holds enough.
    function spend(uint256 n, uint256 held) internal returns (uint256) {
        bytes memory data = abi.encodeWithSignature("Owner_spend(uint256)", n);
        no(alice, 0, data);
        if (n > held) {
            no(host, 0, data);
            return held;
        }
        require(yes(host, 0, data) == held - n, "left");
        return held - n;
    }

    function test_legitimate_spending() public {
        deploy(name(), 0, abi.encode(0));
        yes(alice, 100, abi.encodeWithSignature("Customer_pay(uint256)", 100));
        require(spend(60, 100) == 40, "part");
        require(spend(41, 40) == 40, "too much");
        require(spend(40, 40) == 0, "the rest");
    }
}

// The repaired program must pass the same tests.
contract CorrectedTreasuryTest is TreasuryTest {
    function name() internal pure override returns (string memory) {
        return "merchant-treasury-corrected";
    }
}

// The token vault, with a token of any kind.
abstract contract VaultHost is Playground {
    TestToken token;

    function deposit(uint256 n) internal pure returns (bytes memory) {
        return abi.encodeWithSignature("Saver_deposit(uint256)", n);
    }

    function withdraw(uint256 n) internal pure returns (bytes memory) {
        return abi.encodeWithSignature("Saver_withdraw(uint256)", n);
    }

    // `who` gets `n` tokens, and lets `spender` take them.
    function fund(TestToken t, address who, uint256 n, address spender) internal {
        t.mint(who, n);
        vm.prank(who);
        t.approve(spender, type(uint256).max);
    }

    function saved(address who) internal returns (uint256) {
        return yes(who, 0, abi.encodeWithSignature("Vault_balanceOf(address)", who));
    }

    function openVault(TestToken.Kind kind) internal {
        token = new TestToken(kind);
        deploy("13-token-vault", 0, abi.encode(0, token));
        fund(token, alice, 1000, app);
        fund(token, bob, 1000, app);
        fund(token, carol, 1000, app);
        fund(token, host, 1000, app);
    }

    function holds(address who, uint256 inWallet, uint256 inVault) internal {
        require(token.balanceOf(who) == inWallet && saved(who) == inVault, "an account's tokens");
    }
}

contract VaultTest is VaultHost {
    function test_everyone_has_what_they_put_in() public {
        openVault(TestToken.Kind.Plain);
        require(yes(alice, 0, deposit(100)) == 100, "deposit");
        require(yes(bob, 0, deposit(30)) == 30, "deposit");
        require(yes(alice, 0, deposit(5)) == 105, "a second deposit");
        holds(alice, 895, 105);
        holds(bob, 970, 30);
        holds(host, 1000, 0);
        require(yes(alice, 0, withdraw(60)) == 45, "withdraw");
        holds(alice, 955, 45);
        holds(bob, 970, 30);
        holds(host, 1000, 0);
        require(token.balanceOf(app) == 75 && app.balance == 0, "what the vault holds");
    }

    function test_nobody_can_withdraw_more_than_they_have() public {
        openVault(TestToken.Kind.Plain);
        yes(alice, 0, deposit(100));
        yes(bob, 0, deposit(1));
        no(bob, 0, withdraw(2));
        no(bob, 0, withdraw(101));
        no(carol, 0, withdraw(1));
        no(host, 0, withdraw(1));
        yes(bob, 0, withdraw(1));
        no(bob, 0, withdraw(1));
        holds(bob, 1000, 0);
        holds(alice, 900, 100);
    }

    function test_the_limits_of_a_deposit() public {
        openVault(TestToken.Kind.Plain);
        no(alice, 0, deposit(0));
        no(alice, 0, deposit(1001));
        no(alice, 1, deposit(1));
        fund(token, alice, type(uint256).max - 1000, app);
        no(alice, 0, deposit(type(uint256).max));
        yes(alice, 0, deposit(type(uint256).max - 1));
        no(bob, 0, deposit(1));
        yes(alice, 0, withdraw(type(uint256).max - 1));
        holds(alice, type(uint256).max, 0);
    }

    function test_the_events() public {
        openVault(TestToken.Kind.Plain);
        vm.recordLogs();
        yes(alice, 0, deposit(100));
        yes(alice, 0, withdraw(40));
        Vm.Log[] memory logs = vm.getRecordedLogs();
        uint256 seen;
        for (uint256 i = 0; i < logs.length; i++) {
            bytes32 t = logs[i].topics[0];
            uint256 n = t == keccak256("Log_deposited(address,uint256)")
                ? 100
                : t == keccak256("Log_withdrew(address,uint256)") ? 40 : 0;
            if (n == 0) continue;
            require(keccak256(logs[i].data) == keccak256(abi.encode(alice, n)), "logged wrongly");
            seen++;
        }
        require(seen == 2, "one event for each step");
    }

    function test_a_token_that_returns_nothing() public {
        openVault(TestToken.Kind.Silent);
        yes(alice, 0, deposit(100));
        yes(alice, 0, withdraw(40));
        holds(alice, 940, 60);
    }

    function test_a_token_that_returns_false_credits_nothing() public {
        openVault(TestToken.Kind.Refusing);
        no(alice, 0, deposit(100));
        holds(alice, 1000, 0);
    }

    function test_a_token_that_calls_back_cannot_enter() public {
        openVault(TestToken.Kind.Calling);
        yes(bob, 0, deposit(100));
        Robber robber = new Robber();
        token.mint(address(robber), 10);
        robber.start(app, token, 10);
        uint256 before = robber.tried();
        require(robber.withdraw(4), "a legitimate step was refused");
        require(before > 0 && robber.tried() > before, "the token did not call");
        require(robber.entered() == 0, "the vault was entered during a transfer");
        holds(address(robber), 4, 6);
        holds(bob, 900, 100);
    }
}

contract VaultLimitTest is VaultHost {
    // The verifier assumes that a token moves what it is asked to.
    function test_known_limit_a_token_with_a_fee_leaves_the_last_account_short() public {
        openVault(TestToken.Kind.Fee);
        yes(alice, 0, deposit(100));
        yes(bob, 0, deposit(100));
        require(token.balanceOf(app) == 198, "the token took its fee");
        yes(alice, 0, withdraw(100));
        no(bob, 0, withdraw(100));
        yes(bob, 0, withdraw(98));
        require(saved(bob) == 2 && token.balanceOf(app) == 0, "nothing is left for the rest");
    }

    function test_known_limit_tokens_sent_directly_belong_to_nobody() public {
        openVault(TestToken.Kind.Plain);
        yes(alice, 0, deposit(100));
        token.mint(app, 7);
        no(alice, 0, withdraw(101));
        no(host, 0, withdraw(7));
        yes(alice, 0, withdraw(100));
        require(token.balanceOf(app) == 7, "the surplus");
    }
}

contract PullAuctionTest is Playground {
    bytes constant close = abi.encodeWithSignature("Anyone_close()");
    bytes constant collect = abi.encodeWithSignature("Anyone_collect()");

    function bid(uint256 n) internal pure returns (bytes memory) {
        return abi.encodeWithSignature("Bidder_bid(uint256)", n);
    }

    function owed(address who) internal returns (uint256) {
        return yes(who, 0, abi.encodeWithSignature("Auction_owed(address)", who));
    }

    function start() internal {
        deploy("14-pull-auction", 0, abi.encode(0, 5, block.number + 10));
    }

    function test_losers_and_the_seller_collect() public {
        start();
        no(alice, 5, bid(5));
        yes(alice, 6, bid(6));
        no(bob, 6, bid(6));
        yes(bob, 9, bid(9));
        require(alice.balance == 0 && owed(alice) == 6 && owed(bob) == 0, "the loser is owed the bid");
        require(yes(alice, 0, collect) == 6 && alice.balance == 6, "collected");
        require(yes(alice, 0, collect) == 0 && alice.balance == 6, "only once");
        no(carol, 0, close);
        vm.roll(block.number + 10);
        no(alice, 20, bid(20));
        yes(carol, 0, close);
        no(carol, 0, close);
        require(owed(host) == 9 && owed(bob) == 0 && owed(carol) == 0, "the seller is owed the highest bid");
        require(yes(host, 0, collect) == 9 && host.balance == 9 && app.balance == 0, "the seller is paid");
    }

    function test_all_of_ones_losing_bids_add_up() public {
        start();
        yes(alice, 6, bid(6));
        yes(alice, 7, bid(7));
        yes(bob, 8, bid(8));
        require(owed(alice) == 13 && yes(alice, 0, collect) == 13, "both bids");
        require(app.balance == 8, "the highest bid stays");
    }

    function test_no_bids() public {
        start();
        vm.roll(block.number + 10);
        yes(carol, 0, close);
        require(yes(host, 0, collect) == 0 && app.balance == 0, "nobody is owed anything");
    }

    // In level 09 this leader stops every later bid.
    function test_a_leader_that_refuses_money_blocks_nobody() public {
        start();
        RefusesMoney griefer = new RefusesMoney();
        vm.deal(address(this), 6);
        griefer.bid{value: 6}(app, 6);
        yes(bob, 100, bid(100));
        require(owed(address(griefer)) == 6, "it is still owed its bid");
        no(address(griefer), 0, collect);
        vm.roll(block.number + 10);
        yes(alice, 0, close);
        yes(host, 0, collect);
        require(host.balance == 100 && app.balance == 6, "everyone else is paid");
    }
}
