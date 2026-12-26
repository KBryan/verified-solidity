// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.26;

import "./Scenarios.sol";

// Can the money leave? The verifier proves that every step that happens is
// safe, and not that one can happen. For each contract that holds money, one
// party stops answering, or refuses to be paid, and the others carry on.
//
// A test named test_known_limit_* shows money that can stay behind, or a rule
// that can be got around. It is a finding in research/verum/evaluation, and it
// passing does not mean that the behaviour is right.

// An account that cannot be paid.
contract Refuser {}

abstract contract Liveness is Pair {
    function can(address who, uint256 value, bytes memory data) internal returns (bool ok) {
        uint256 id = vm.snapshotState();
        ok = run(app, who, value, data).ok;
        vm.revertToState(id);
    }

    // Before block `d` only the step is possible, and from it only the timeout.
    function boundary(uint256 d, address who, uint256 value, bytes memory data, address late, bytes memory timeout)
        internal
    {
        for (uint256 b = d - 1; b <= d + 1; b++) {
            vm.roll(b);
            require(can(who, value, data) == (b < d), "the step and its deadline");
            require(can(late, 0, timeout) == (b >= d), "the timeout and its deadline");
        }
    }

    function paid(address who, bytes memory data) internal returns (uint256[5] memory) {
        Outcome memory o = run(app, who, 0, data);
        require(o.ok, "a party cannot recover their money");
        return o.paid;
    }

    function step(uint256 n) internal pure returns (bytes memory) {
        return abi.encodeWithSignature(string.concat("_reachp_", n == 2 ? "2" : n == 3 ? "3" : "4", "((uint256))"), 0);
    }

    function deployBy(address who, string memory name, uint256 value, bytes memory args) internal {
        app = create(who, value, abi.encodePacked(vm.getCode(string.concat(name, ".sol:ReachContract")), args));
        require(app != address(0), "deploy");
    }
}

contract CoinTossLiveness is Liveness {
    bytes constant play = abi.encodeWithSignature("_reachp_1((uint256,bool))", 0, true);
    bytes constant openIt = abi.encodeWithSignature("_reachp_3((uint256,uint256,bool))", 0, 7, true);

    function start(address by, uint256 d1, uint256 d2) internal {
        deployBy(by, "05-coin-toss", 5, abi.encode(0, uint256(keccak256(abi.encode(7, true))), 5, d1, d2));
    }

    function test_nobody_plays() public {
        uint256 d = block.number + 10;
        start(host, d, d + 10);
        boundary(d, bob, 5, play, host, step(2));
        require(paid(host, step(2))[0] == 5 && app.balance == 0, "alice recovers her stake");
    }

    function test_alice_is_absent() public {
        uint256 d = block.number + 10;
        start(host, d, d + 10);
        yes(bob, 5, play);
        boundary(d + 10, host, 0, openIt, bob, step(4));
        require(paid(bob, step(4))[2] == 10 && app.balance == 0, "bob receives both stakes");
    }

    // F6: nothing limits the deadlines. Bob can see them before he plays.
    function test_known_limit_a_far_deadline_locks_the_stake() public {
        start(host, block.number + 10, type(uint256).max);
        yes(bob, 5, play);
        vm.roll(1e15);
        require(!can(bob, 0, step(4)) && app.balance == 10, "locked while alice is silent");
        require(can(host, 0, openIt), "only alice can end it");
    }

    // However late Bob plays, Alice has a block to open in.
    function test_alice_can_answer_the_latest_play() public {
        uint256 d = block.number + 10;
        start(host, d, d + 1);
        vm.roll(d - 1);
        yes(bob, 5, play);
        vm.roll(d);
        require(can(host, 0, openIt) && !can(bob, 0, step(4)), "alice is too late");
    }
}

contract RpsLiveness is Liveness {
    bytes constant openIt = abi.encodeWithSignature("_reachp_3((uint256,uint256,uint256))", 0, 7, 1);

    function start(uint256 d1, uint256 d2) internal {
        deployBy(host, "06-rock-paper-scissors", 5, abi.encode(0, uint256(keccak256(abi.encode(7, 1))), 5, d1, d2));
    }

    function play(uint256 hand) internal pure returns (bytes memory) {
        return abi.encodeWithSignature("_reachp_1((uint256,uint256))", 0, hand);
    }

    function test_nobody_plays() public {
        uint256 d = block.number + 10;
        start(d, d + 10);
        boundary(d, bob, 5, play(0), host, step(2));
        require(paid(host, step(2))[0] == 5 && app.balance == 0, "alice recovers her stake");
    }

    function test_alice_is_absent() public {
        uint256 d = block.number + 10;
        start(d, d + 10);
        yes(bob, 5, play(0));
        boundary(d + 10, host, 0, openIt, bob, step(4));
        require(paid(bob, step(4))[2] == 10 && app.balance == 0, "bob receives both stakes");
    }

    function test_known_limit_a_far_deadline_locks_the_stake() public {
        start(block.number + 10, type(uint256).max);
        yes(bob, 5, play(0));
        vm.roll(1e15);
        require(!can(bob, 0, step(4)) && app.balance == 10, "locked while alice is silent");
    }

    // However late Bob plays, Alice has a block to open in.
    function test_alice_can_answer_the_latest_play() public {
        uint256 d = block.number + 10;
        start(d, d + 1);
        vm.roll(d - 1);
        yes(bob, 5, play(0));
        vm.roll(d);
        require(can(host, 0, openIt) && !can(bob, 0, step(4)), "alice is too late");
    }

    // F4: a draw pays both players in one step, so a Bob who cannot be paid
    // stops Alice from recovering her stake, at the cost of his own.
    function test_known_limit_a_draw_with_a_player_who_refuses_money() public {
        address refuser = address(new Refuser());
        start(block.number + 10, block.number + 20);
        yes(refuser, 5, play(1));
        require(!can(host, 0, openIt), "a draw cannot be settled");
        vm.roll(block.number + 20);
        require(!can(host, 0, step(4)) && app.balance == 10, "nor can the timeout");
    }
}

contract ShopLiveness is Liveness {
    // Holds no money, so nothing can be locked in; sales just stop.
    function test_a_merchant_who_refuses_money_sells_nothing() public {
        deployBy(address(new Refuser()), "07-merchant-shop", 0, abi.encode(0, 3, 10));
        require(!can(alice, 3, abi.encodeWithSignature("Customer_buy(uint256)", 1)), "sold");
        require(app.balance == 0, "held");
    }
}

contract EscrowLiveness is Liveness {
    function decide(bool approved) internal pure returns (bytes memory) {
        return abi.encodeWithSignature("_reachp_1((uint256,bool))", 0, approved);
    }

    function start(address seller, uint256 d) internal {
        deployBy(host, "08-escrow", 5, abi.encode(0, seller, 5, d));
    }

    function test_the_deadline() public {
        uint256 d = block.number + 10;
        start(bob, d);
        boundary(d, host, 0, decide(true), host, step(2));
        require(paid(host, step(2))[0] == 5 && app.balance == 0, "the buyer recovers the deposit");
    }

    function test_a_seller_who_refuses_money() public {
        start(address(new Refuser()), block.number + 10);
        require(!can(host, 0, decide(true)), "paid");
        require(paid(host, decide(false))[0] == 5, "the buyer can still decline");
    }

    // F5: only the buyer can end it, even after the deadline. The money is
    // theirs, so nobody else loses by it.
    function test_known_limit_an_absent_buyer_leaves_the_deposit() public {
        start(bob, block.number + 10);
        vm.roll(block.number + 10);
        require(!can(bob, 0, step(2)) && !can(carol, 0, step(2)), "someone else ended it");
    }
}

contract AuctionLiveness is Liveness {
    function bid(uint256 n) internal pure returns (bytes memory) {
        return abi.encodeWithSignature("Bidder_bid(uint256)", n);
    }

    function test_the_deadline() public {
        uint256 d = block.number + 10;
        deployBy(host, "09-auction", 0, abi.encode(0, 5, d));
        yes(alice, 6, bid(6));
        boundary(d, bob, 7, bid(7), host, step(3));
        require(paid(host, step(3))[0] == 6 && app.balance == 0, "the seller is paid");
    }

    function test_no_bids() public {
        deployBy(host, "09-auction", 0, abi.encode(0, 5, block.number + 10));
        vm.roll(block.number + 10);
        paid(host, step(3));
    }

    // F5: only the seller can close, so if they are gone the bid stays.
    function test_known_limit_an_absent_seller_locks_the_highest_bid() public {
        deployBy(host, "09-auction", 0, abi.encode(0, 5, block.number + 10));
        yes(alice, 6, bid(6));
        vm.roll(block.number + 1000000);
        require(!can(alice, 0, step(3)) && !can(carol, 0, step(3)), "someone else closed it");
        require(!can(bob, 7, bid(7)) && app.balance == 6, "locked");
    }

    // F4: the first bid "refunds" nothing to the seller, and that still fails
    // if the seller cannot be paid. Nobody can bid, and no money is at risk.
    function test_known_limit_a_seller_who_refuses_money_gets_no_bids() public {
        deployBy(address(new Refuser()), "09-auction", 0, abi.encode(0, 5, block.number + 10));
        require(!can(alice, 6, bid(6)) && app.balance == 0, "a bid was accepted");
    }
}

contract MultisigLiveness is Liveness {
    function propose(address to, uint256 n) internal pure returns (bytes memory) {
        return abi.encodeWithSignature("Owner_propose(address,uint256)", to, n);
    }

    function approve(uint256 id, address to, uint256 n) internal pure returns (bytes memory) {
        return abi.encodeWithSignature("Owner_approve(uint256,address,uint256)", id, to, n);
    }

    function start() internal {
        deployBy(host, "10-multisig-treasury", 0, abi.encode(0, alice, bob, carol));
        yes(host, 100, abi.encodeWithSignature("Anyone_deposit(uint256)", 100));
    }

    function test_any_one_owner_is_absent() public {
        address[3] memory owners = [alice, bob, carol];
        for (uint256 i = 0; i < 3; i++) {
            start();
            require(run(app, owners[(i + 1) % 3], 0, propose(payee, 100)).ok, "propose");
            require(paid(owners[(i + 2) % 3], approve(1, payee, 100))[4] == 100 && app.balance == 0, "two owners can empty it");
        }
    }

    function test_a_payee_who_refuses_money_blocks_only_that_payment() public {
        start();
        address refuser = address(new Refuser());
        yes(alice, 0, propose(refuser, 60));
        require(!can(bob, 0, approve(1, refuser, 60)), "paid");
        yes(alice, 0, propose(payee, 100));
        require(paid(bob, approve(2, payee, 100))[4] == 100, "the next proposal is unaffected");
    }

    // F8: an approval is only good for the payment it names. Alice's
    // transactions arrive before the approvals that others have sent.
    function test_a_replaced_proposal_cannot_use_the_approval() public {
        start();
        yes(alice, 0, propose(payee, 1));
        yes(alice, 0, propose(alice, 100));
        require(!can(bob, 0, approve(1, payee, 1)), "approved another payment");
        // Not even when only one part differs.
        yes(alice, 0, propose(alice, 1));
        require(!can(bob, 0, approve(3, payee, 1)), "another payee");
        yes(alice, 0, propose(payee, 100));
        require(!can(bob, 0, approve(4, payee, 1)), "another amount");
        require(app.balance == 100, "nothing was paid");
    }

    function test_a_repeated_proposal_cannot_use_a_late_approval() public {
        start();
        yes(alice, 0, propose(alice, 40));
        // Bob and Carol both approve. Carol's arrives first, and pays.
        require(paid(carol, approve(1, alice, 40))[1] == 40, "paid once");
        yes(alice, 0, propose(alice, 40));
        require(!can(bob, 0, approve(1, alice, 40)), "one approval paid twice");
        require(can(bob, 0, approve(2, alice, 40)), "a new approval is good");
    }
}

contract GranaryLiveness is Liveness {
    bytes constant join = abi.encodeWithSignature("Villager_join()");
    bytes constant take = abi.encodeWithSignature("Villager_takeRation()");

    function start() internal {
        deployBy(host, "11-village-granary", 0, abi.encode(0));
        yes(alice, 0, join);
        yes(carol, 100, abi.encodeWithSignature("Villager_donate(uint256)", 100));
    }

    function test_an_absent_member_does_not_block_others() public {
        start();
        yes(bob, 0, join);
        require(paid(alice, take)[1] == 50, "a half");
    }

    function test_a_member_who_refuses_money_blocks_only_themselves() public {
        start();
        address refuser = address(new Refuser());
        yes(refuser, 0, join);
        require(!can(refuser, 0, take), "paid");
        require(paid(alice, take)[1] == 50, "a half");
    }

    function test_shares_are_equal_and_nothing_is_left() public {
        start();
        yes(bob, 0, join);
        yes(host, 0, join);
        // One wei does not divide by three; the last member receives it.
        require(paid(alice, take)[1] == 33 && paid(bob, take)[2] == 33 && paid(host, take)[0] == 34, "shares");
        require(app.balance == 0, "a remainder");
    }

    // F1: shares are of what is there at the time, so they are equal only if
    // nobody joins or donates in between.
    function test_known_limit_joining_or_donating_in_between_changes_the_shares() public {
        start();
        yes(bob, 0, join);
        require(paid(alice, take)[1] == 50, "a half");
        yes(host, 0, join);
        require(paid(bob, take)[2] == 25, "a half of the rest");
        yes(carol, 100, abi.encodeWithSignature("Villager_donate(uint256)", 100));
        require(paid(host, take)[0] == 125 && app.balance == 0, "the rest, and the donation");
    }
}

contract CoordinationLiveness is Liveness {
    bytes constant accept = abi.encodeWithSignature("Worker_accept()");
    bytes constant execute = abi.encodeWithSignature("Agent_execute()");

    function start(address second, uint256 d) internal {
        deployBy(host, "12-agent-coordination", 20, abi.encode(0, alice, second, 10, d));
        yes(alice, 0, accept);
    }

    function test_a_worker_is_absent() public {
        uint256 d = block.number + 10;
        start(bob, d);
        boundary(d, bob, 0, accept, host, step(3));
        require(paid(host, step(3))[0] == 20 && app.balance == 0, "the proposer recovers the reward");
    }

    function test_the_proposer_is_absent() public {
        uint256 d = block.number + 10;
        start(bob, d);
        yes(bob, 0, accept);
        boundary(d, carol, 0, execute, host, step(3));
        vm.roll(d - 1);
        uint256[5] memory got = paid(alice, execute);
        require(got[1] == 10 && got[2] == 10, "a worker can execute without the proposer");
    }

    // F4: both workers are paid in one step, so one who cannot be paid costs
    // the other their share. The proposer recovers it after the deadline.
    function test_known_limit_a_worker_who_refuses_money_blocks_the_other() public {
        uint256 d = block.number + 10;
        address refuser = address(new Refuser());
        start(refuser, d);
        yes(refuser, 0, accept);
        require(!can(alice, 0, execute), "paid");
        vm.roll(d);
        require(paid(host, step(3))[0] == 20, "refunded");
    }

    // F5: after the deadline only the proposer can end it. The money is theirs.
    function test_known_limit_an_absent_proposer_leaves_the_reward() public {
        uint256 d = block.number + 10;
        start(bob, d);
        vm.roll(d);
        require(!can(alice, 0, step(3)) && !can(carol, 0, step(3)) && app.balance == 20, "someone else ended it");
    }
}

contract VaultLiveness is Liveness, VaultHost {
    // Whatever the others did, everyone can withdraw all they have.
    function testFuzz_everyone_can_leave_in_any_order(uint256 seed) public {
        openVault(TestToken.Kind.Plain);
        for (uint256 i = 0; i < 12; i++) {
            uint256 r = uint256(keccak256(abi.encode(seed, i)));
            address who = watched[r % 4];
            if (r & 256 == 0) run(app, who, 0, deposit((r >> 16) % 300));
            else run(app, who, 0, withdraw((r >> 16) % 300));
        }
        uint256 first = seed % 4;
        uint256 stride = seed & 4 == 0 ? 1 : 3;
        for (uint256 i = 0; i < 4; i++) {
            address who = watched[(first + i * stride) % 4];
            require(run(app, who, 0, withdraw(saved(who))).ok, "an account cannot leave");
            holds(who, 1000, 0);
        }
        require(token.balanceOf(app) == 0, "something is left");
    }

    function test_an_account_that_the_token_blocks_stops_only_itself() public {
        openVault(TestToken.Kind.Plain);
        yes(alice, 0, deposit(100));
        yes(bob, 0, deposit(100));
        token.block_(alice);
        require(!can(alice, 0, withdraw(100)), "paid");
        yes(bob, 0, withdraw(100));
        yes(carol, 0, deposit(5));
        holds(bob, 1000, 0);
        require(saved(alice) == 100 && token.balanceOf(app) == 105, "alice's tokens stay hers");
    }
}

contract PullAuctionLiveness is Liveness {
    bytes constant close = abi.encodeWithSignature("Anyone_close()");
    bytes constant collect = abi.encodeWithSignature("Anyone_collect()");

    function bid(uint256 n) internal pure returns (bytes memory) {
        return abi.encodeWithSignature("Bidder_bid(uint256)", n);
    }

    function start(address seller) internal {
        deployBy(seller, "14-pull-auction", 0, abi.encode(0, 5, block.number + 10));
    }

    function test_the_deadline() public {
        start(host);
        yes(alice, 6, bid(6));
        boundary(block.number + 10, bob, 7, bid(7), carol, close);
    }

    // F5 in level 09: an absent seller locks the highest bid. Here somebody
    // else closes, and the money waits for the seller.
    function test_an_absent_seller_blocks_nobody() public {
        start(host);
        yes(alice, 6, bid(6));
        yes(bob, 9, bid(9));
        vm.roll(block.number + 1000000);
        yes(carol, 0, close);
        require(paid(alice, collect)[1] == 6, "the loser leaves");
        require(paid(host, collect)[0] == 9 && app.balance == 0, "the seller comes back");
    }

    // F4 in level 09: a seller who cannot be paid gets no bids.
    function test_a_seller_who_refuses_money_blocks_only_themselves() public {
        start(address(new Refuser()));
        yes(alice, 6, bid(6));
        yes(bob, 9, bid(9));
        vm.roll(block.number + 10);
        yes(carol, 0, close);
        require(paid(alice, collect)[1] == 6 && app.balance == 9, "the loser leaves");
    }

    // Whatever was bid, everyone gets their losing bids, in any order.
    function testFuzz_everyone_can_leave_in_any_order(uint256 seed) public {
        start(host);
        uint256[5] memory lost;
        uint256 highest = 5;
        uint256 leader = 5;
        for (uint256 i = 0; i < 8; i++) {
            uint256 r = uint256(keccak256(abi.encode(seed, i)));
            uint256 n = highest + 1 + (r >> 8) % 50;
            require(run(app, watched[r % 4], n, bid(n)).ok, "a bid");
            if (leader < 5) lost[leader] += highest;
            (leader, highest) = (r % 4, n);
        }
        vm.roll(block.number + 10);
        require(run(app, carol, 0, close).ok, "close");
        lost[0] += highest;
        for (uint256 i = 0; i < 4; i++) {
            uint256 w = (seed % 4 + i) % 4;
            require(paid(watched[w], collect)[w] == lost[w], "not what is owed");
        }
        require(app.balance == 0, "something is left");
    }

    // The contract never ends, so whoever never collects leaves money there.
    function test_known_limit_what_nobody_collects_stays() public {
        start(host);
        yes(alice, 6, bid(6));
        yes(bob, 9, bid(9));
        vm.roll(block.number + 10);
        yes(carol, 0, close);
        yes(host, 0, collect);
        require(paid(carol, collect)[3] == 0 && app.balance == 6, "somebody else took it");
    }
}

contract TreasuryLiveness is Liveness {
    function spend(uint256 n) internal pure returns (bytes memory) {
        return abi.encodeWithSignature("Owner_spend(uint256)", n);
    }

    function test_the_merchant_can_empty_it() public {
        deployBy(host, "merchant-treasury", 0, abi.encode(0));
        yes(alice, 100, abi.encodeWithSignature("Customer_pay(uint256)", 100));
        require(paid(host, spend(100))[0] == 100 && app.balance == 0, "everything");
    }

    // F4 and F5: only the merchant can be paid, and only at the address that
    // deployed. If it cannot receive ether, or is lost, the money stays.
    function test_known_limit_a_merchant_who_refuses_money_locks_it() public {
        address refuser = address(new Refuser());
        deployBy(refuser, "merchant-treasury", 0, abi.encode(0));
        yes(alice, 100, abi.encodeWithSignature("Customer_pay(uint256)", 100));
        require(!can(refuser, 0, spend(100)) && app.balance == 100, "locked");
    }
}
