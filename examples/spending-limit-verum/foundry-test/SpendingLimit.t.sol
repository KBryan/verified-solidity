// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.26;

// Who can take money out, how much of it, and when. The last test compares the
// contract with a record of every payment, which knows nothing of how the
// program counts.

interface Vm {
    function deal(address who, uint256 balance) external;
    function prank(address sender) external;
    function roll(uint256 blockNumber) external;
    function getCode(string calldata artifact) external view returns (bytes memory);
}

contract SpendingLimitTest {
    event Create(uint256 gas);
    event Step(string what, uint256 gas);

    Vm constant vm = Vm(address(uint160(uint256(keccak256("hevm cheat code")))));
    address constant owner = address(0x0EE);
    address constant spender = address(0x59E);
    address constant other = address(0xCA401);
    address constant shop = address(0x5409);
    uint256 constant LIMIT = 100;
    uint256 constant PERIOD = 10;
    address app;

    function create(address who, uint256 value, uint256 limit, uint256 period) internal returns (address a) {
        bytes memory code =
            abi.encodePacked(vm.getCode("index.main.sol:ReachContract"), abi.encode(0, who, limit, period));
        vm.deal(owner, value);
        vm.prank(owner);
        uint256 used = gasleft();
        assembly {
            a := create(value, add(code, 0x20), mload(code))
        }
        emit Create(used - gasleft());
        vm.deal(owner, 0);
    }

    function start() internal {
        vm.roll(1000);
        app = create(spender, 0, LIMIT, PERIOD);
        require(app != address(0), "deploy");
    }

    function call(address who, uint256 value, bytes memory data) internal returns (bool ok, bytes memory ret) {
        uint256 had = who.balance;
        vm.deal(who, had + value);
        vm.prank(who);
        uint256 used = gasleft();
        (ok, ret) = app.call{value: value}(data);
        emit Step(ok ? "accepted" : "refused", used - gasleft());
        if (!ok) vm.deal(who, had);
    }

    function fund(address who, uint256 amount, uint256 value) internal returns (bool ok) {
        (ok,) = call(who, value, abi.encodeWithSignature("Funder_fund(uint256)", amount));
    }

    function spend(address who, address to, uint256 amount) internal returns (bool ok, uint256 left) {
        bytes memory ret;
        (ok, ret) = call(who, 0, abi.encodeWithSignature("Spender_spend(address,uint256)", to, amount));
        if (ok) left = abi.decode(ret, (uint256));
    }

    function spends(address who, uint256 amount) internal returns (bool ok) {
        (ok,) = spend(who, shop, amount);
    }

    function close(address who) internal returns (bool ok) {
        (ok,) = call(who, 0, abi.encodeWithSignature("Control_close()"));
    }

    function test_only_the_spender_spends() public {
        start();
        require(fund(other, 500, 500), "fund");
        require(!spends(owner, 1) && !spends(other, 1) && !spends(shop, 1), "somebody else spent");
        (bool ok, uint256 left) = spend(spender, shop, 30);
        require(ok && left == LIMIT - 30, "the spender");
        require(shop.balance == 30 && app.balance == 470 && spender.balance == 0, "who is paid");
    }

    function test_the_limit_counts_the_whole_period() public {
        start();
        require(fund(other, 500, 500), "fund");
        require(!spends(spender, LIMIT + 1), "more than the limit at once");
        require(spends(spender, 60), "first");
        require(!spends(spender, 41), "more than the limit in two payments");
        require(spends(spender, 40), "exactly the limit");
        require(!spends(spender, 1), "one more");
        // The period began in block 1000, with the first payment.
        vm.roll(1000 + PERIOD - 1);
        require(!spends(spender, 1), "the last block of the period");
        vm.roll(1000 + PERIOD);
        require(spends(spender, LIMIT), "the next period");
        require(!spends(spender, 1), "its limit");
        require(shop.balance == 200 && app.balance == 300, "what was paid");
    }

    function test_never_more_than_it_holds() public {
        start();
        require(!spends(spender, 1), "from nothing");
        require(fund(other, 50, 50), "fund");
        require(!spends(spender, 51), "more than it holds");
        require(spends(spender, 50), "all of it");
        require(app.balance == 0, "empty");
    }

    function test_payments_are_exact() public {
        start();
        require(!fund(other, 50, 49) && !fund(other, 50, 51) && !fund(other, 50, 0), "another payment");
        (bool ok,) = call(spender, 1, abi.encodeWithSignature("Spender_spend(address,uint256)", shop, 0));
        require(!ok, "money with a call that takes none");
        (ok,) = call(other, 1, "");
        require(!ok && app.balance == 0, "money without a call");
    }

    function test_closing_is_final() public {
        start();
        require(fund(other, 500, 500) && spends(spender, 10), "setup");
        require(!close(spender) && !close(other), "somebody else closed it");
        require(close(owner), "the owner");
        require(owner.balance == 490 && app.balance == 0, "what is left");
        require(!close(owner) && !fund(other, 1, 1) && !spends(spender, 0), "after the end");
    }

    function test_a_bad_deployment_is_refused() public {
        require(create(spender, 0, 0, PERIOD) == address(0), "no limit");
        require(create(spender, 0, LIMIT, 0) == address(0), "no period");
        require(create(spender, 1, LIMIT, PERIOD) == address(0), "money at deployment");
        // No block is so late, but then nothing can be spent, and it can be closed.
        app = create(spender, 0, LIMIT, type(uint256).max);
        require(fund(other, 5, 5) && !spends(spender, 1) && close(owner), "a period that never ends");
    }

    // The gas of one call of each kind: run with --isolate, so that each is a
    // transaction of its own.
    function test_benchmark() public {
        start();
        require(fund(other, 500, 500) && spends(spender, 30) && close(owner), "one of each");
    }

    uint256[] paidAt;
    uint256[] paid;

    // Any payment that is accepted must leave the sum of its period within the
    // limit, and one that is refused must break a rule.
    function test_random_payments(uint256[24] calldata picks) public {
        start();
        uint256 held;
        uint256 first;
        uint256 b = 1000;
        for (uint256 i = 0; i < picks.length; i++) {
            uint256 p = picks[i];
            uint256 amount = (p >> 8) % 140;
            b += (p >> 16) % 5;
            vm.roll(b);
            if (p % 4 == 0) {
                require(fund(other, amount, amount), "fund");
                held += amount;
                continue;
            }
            // A period begins with the first payment after the last one ended.
            bool begins = paid.length == 0 || b >= paidAt[first] + PERIOD;
            uint256 sum = 0;
            if (!begins) for (uint256 j = first; j < paid.length; j++) sum += paid[j];
            bool may = amount <= held && sum + amount <= LIMIT;
            require(spends(spender, amount) == may, "accepted or refused");
            if (may) {
                if (begins) first = paid.length;
                paid.push(amount);
                paidAt.push(b);
                held -= amount;
            }
            require(app.balance == held, "what it holds");
        }
    }
}
