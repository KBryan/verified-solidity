// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.26;

// Runs the Reach-emitted contracts (copied into src/ by run.sh) with recipients
// that write to storage, refuse, waste gas, or call back while they are paid.
// Run it with --isolate, as run.sh does: each call is then a transaction of its
// own, whose storage starts cold, as the tests with 2,300 gas need.
// No forge-std dependency: plain requires keep the scratch project offline.
import "./Wallet.sol";
import "./TestToken.sol";

/// The Foundry cheatcodes used, declared locally.
interface Vm {
    function getCode(string calldata) external returns (bytes memory);
    function deal(address, uint256) external;
    function computeCreateAddress(address, uint256) external pure returns (address);
}

/// A remote contract, which can send ether to its caller, and does not mind if
/// that is refused.
contract Remote {
    uint256 back;
    uint256 public refused;

    receive() external payable {}

    function set(uint256 b) external {
        back = b;
    }

    function f() external payable {
        if (back == 0) return;
        (bool ok,) = msg.sender.call{value: back}("");
        if (!ok) refused++;
    }
}

contract PayTest {
    Vm constant vm = Vm(0x7109709ECfa91a80626fF3989D68f67F5b1DD12D);
    bytes constant claim = abi.encodeWithSignature("claim()");
    bytes constant nothing = abi.encodeWithSignature("take(uint256)", 0);
    bytes constant put = abi.encodeWithSignature("put()");
    bytes constant end = abi.encodeWithSignature("end()");
    bytes constant numbered = abi.encodeWithSignature("_reachp_2((uint256,bool))", 0, false);
    bytes constant sweep = abi.encodeWithSignature("sweep()");
    bytes constant quiet = abi.encodeWithSignature("quiet()");
    bytes constant go = abi.encodeWithSignature("go()");
    Wallet w;
    Remote remote;

    receive() external payable {}

    function setUp() public {
        vm.deal(address(this), 1 ether);
        w = new Wallet();
        remote = new Remote();
        vm.deal(address(w), 100);
        vm.deal(address(remote), 100);
    }

    function code(string memory name, bytes memory args) internal returns (bytes memory) {
        return abi.encodePacked(vm.getCode(string.concat("index.", name, ".sol:ReachContract")), args);
    }

    function call(address a, uint256 value, bytes memory data) internal returns (bool ok) {
        (ok,) = a.call{value: value}(data);
    }

    // As Solidity's `.transfer` does.
    function with2300(address a, uint256 value) internal returns (bool) {
        return payable(a).send(value);
    }

    function number(address a, string memory v) internal view returns (uint256) {
        (bool ok, bytes memory ret) = a.staticcall(abi.encodeWithSignature(v));
        require(ok, "a view is refused between steps");
        return abi.decode(ret, (uint256));
    }

    function claimFor(address who) internal pure returns (bytes memory) {
        return abi.encodeWithSignature("claimFor(address)", who);
    }

    // `main`, holding 20 wei, deployed by the wallet.
    function open() internal returns (address a) {
        vm.deal(address(w), 100);
        w.set(Wallet.Act.Take);
        a = w.deploy(code("main", abi.encode(uint256(0))), 20);
        vm.deal(address(w), 100);
    }

    function again() internal view returns (bytes[] memory all) {
        all = new bytes[](6);
        (all[0], all[1], all[2]) = (claim, claimFor(address(w)), nothing);
        (all[3], all[4], all[5]) = (put, end, numbered);
    }

    function only(bytes memory one) internal pure returns (bytes[] memory all) {
        all = new bytes[](1);
        all[0] = one;
    }

    function gained(uint256 paid) internal view {
        require(address(w).balance == 100 + paid, "the wallet's balance");
        require(w.tried() > 0, "nothing called back");
        require(w.entered() == 0, "the contract was entered again");
        require(w.viewed() == 0, "a view was read during a payment");
    }

    // The contract can still be used to its end, and pays out the rest.
    function finish(address a, uint256 claims, uint256 held) internal {
        w.set(Wallet.Act.Take);
        vm.deal(address(w), 100);
        require(number(a, "claims()") == claims && a.balance == held, "the state");
        require(call(a, 1, put), "put");
        require(call(a, 0, end), "the contract is stuck");
        require(a.balance == 0 && address(w).balance == 101 + held, "the rest");
        ended(a);
    }

    function ended(address a) internal {
        bytes[] memory all = again();
        for (uint256 i = 0; i < all.length; i++) require(!call(a, 0, all[i]), "ran after the end");
        require(number(a, "_reachCurrentTime()") == 0, "a getter is refused after the end");
        require(!call(a, 1, "") && !with2300(a, 1), "took ether after the end");
    }

    function test_a_wallet_that_needs_gas_is_paid() public {
        address a = open();
        w.set(Wallet.Act.Store);
        require(w.run(a, 0, claim) && w.received() == 1 && address(w).balance == 101, "claim");
        require(w.run(a, 0, claimFor(address(w))) && w.received() == 3, "two payments");
        require(address(w).balance == 103, "paid");
        w.set(Wallet.Act.Store);
        vm.deal(address(w), 100);
        require(call(a, 0, end) && w.received() == 1 && address(w).balance == 117, "the last payment");
        ended(a);
    }

    // The proof says at most three claims. Without the lock this pays nine.
    function test_a_recipient_cannot_claim_more_than_was_proved() public {
        address a = open();
        w.set(Wallet.Act.Attack, a, only(claim), "claims()");
        require(w.run(a, 0, claim), "the claim itself");
        gained(1);
        w.set(Wallet.Act.Attack, a, only(claim), "claims()");
        require(w.run(a, 0, claim), "the second claim");
        gained(2);
        finish(a, 2, 18);
    }

    function test_no_entry_point_runs_during_a_payment() public {
        bytes[3] memory first = [claim, nothing, claimFor(address(w))];
        uint8[3] memory pays = [1, 0, 2];
        for (uint256 i = 0; i < 3; i++) {
            address a = open();
            w.set(Wallet.Act.Attack, a, again(), "claims()");
            require(w.run(a, 0, first[i]), "the step itself");
            gained(pays[i]);
            require(w.tried() == (i == 2 ? 2 : 1), "called back from each payment");
            finish(a, 1, 20 - pays[i]);
        }
    }

    function test_no_entry_point_runs_during_the_last_payment() public {
        address a = open();
        w.set(Wallet.Act.Attack, a, again(), "claims()");
        require(call(a, 0, end), "end");
        gained(20);
        ended(a);
    }

    // A recipient that insists reverts its own step, and nothing else.
    function test_a_recipient_that_insists_gets_nothing() public {
        address a = open();
        w.set(Wallet.Act.Insist, a, again(), "claims()");
        require(!w.run(a, 0, claim) && address(w).balance == 100, "paid");
        finish(a, 0, 20);
    }

    // Either everyone is paid or nobody is.
    function test_a_payment_that_fails_reverts_the_step() public {
        Wallet.Act[2] memory acts = [Wallet.Act.Refuse, Wallet.Act.Spin];
        for (uint256 i = 0; i < 2; i++) {
            address a = open();
            Wallet good = new Wallet();
            w.set(acts[i]);
            require(!w.run{gas: 2000000}(a, 0, claim), "claimed");
            require(!w.run{gas: 2000000}(a, 0, nothing), "paid nothing");
            require(!w.run{gas: 2000000}(a, 0, claimFor(address(good))), "the second refuses");
            require(!good.run{gas: 2000000}(a, 0, claimFor(address(w))), "the first refuses");
            (bool ok,) = a.call{gas: 2000000}(end);
            require(!ok, "the last refuses");
            require(address(good).balance == 0 && address(w).balance == 100, "someone was paid");
            finish(a, 0, 20);
        }
    }

    // The error is the contract's own, and names the line of the program.
    function test_a_payment_that_fails_gives_a_reach_error() public {
        address a = open();
        w.set(Wallet.Act.Refuse);
        (bool ok, bytes memory ret) = a.call(claimFor(address(w)));
        require(!ok && ret.length == 36 && bytes4(ret) == bytes4(keccak256("ReachError(uint256)")), "error");
    }

    // Copying 300,000 bytes needs more gas than is left.
    function test_what_a_recipient_returns_is_not_copied() public {
        address a = open();
        w.set(Wallet.Act.Return);
        require(w.run{gas: 480000}(a, 0, claim) && address(w).balance == 101, "the caller paid for the data");
    }

    function test_ether_is_refused_during_a_payment() public {
        address a = open();
        w.set(Wallet.Act.Back);
        require(w.run(a, 0, claim) && w.bounced() == 0 && w.received() == 1, "taken back");
        finish(a, 1, 19);
    }

    function openUntracked() internal returns (address a) {
        a = w.deploy(code("untracked", abi.encode(uint256(0), address(remote))), 0);
    }

    function test_untracked_ether_until_the_end() public {
        address a = openUntracked();
        require(with2300(a, 5) && call(a, 2, ""), "refused before a step");
        vm.deal(address(w), 100);
        w.set(Wallet.Act.Back);
        require(w.run(a, 0, sweep) && w.received() == 1 && w.bounced() == 0, "taken during a payment");
        require(address(w).balance == 107 && a.balance == 0, "sweep");

        require(with2300(a, 5), "refused between steps");
        w.set(Wallet.Act.Attack, a, only(sweep), "");
        require(w.run(a, 0, sweep), "sweep");
        gained(12);

        // Nothing can be left behind by the step that ends the program.
        require(with2300(a, 5), "refused before the last step");
        w.set(Wallet.Act.Back);
        require(w.run(a, 0, end) && w.bounced() == 0 && address(w).balance == 117 && a.balance == 0, "end");
        require(!with2300(a, 5) && !call(a, 5, "") && !call(a, 0, ""), "took ether after the end");
        require(!call(a, 0, sweep) && !call(a, 0, quiet) && !call(a, 0, end), "ran after the end");
    }

    // A remote call without a bill refuses ether, and need not fail for it.
    function test_untracked_ether_is_refused_during_a_remote_call() public {
        address a = openUntracked();
        remote.set(3);
        require(call(a, 0, quiet) && remote.refused() == 1 && a.balance == 0, "taken");
        require(with2300(a, 5), "refused after a remote call");
    }

    // Ether, a token, a remote call that sends ether back, and ether twice more.
    function test_payments_around_a_token_and_a_remote_call() public {
        TestToken tok = new TestToken();
        tok.mint(address(this), 100);
        address a;
        bytes memory c = code("mixed", abi.encode(uint256(0), address(tok), address(remote)));
        assembly {
            a := create(0, add(c, 32), mload(c))
        }
        tok.approve(a, 100);
        require(call(a, 20, abi.encodeWithSignature("_reachp_1((uint256))", 0)), "fund");
        remote.set(3);
        Wallet.Act[2] memory acts = [Wallet.Act.Attack, Wallet.Act.Back];
        for (uint256 i = 0; i < 2; i++) {
            w.set(acts[i], a, only(go), "times()");
            vm.deal(address(w), 100);
            require(w.run(a, 0, go), "go");
            require(address(w).balance == 105 && tok.balanceOf(address(w)) == i + 1, "paid");
            require(w.received() == 3 && w.tried() == (i == 0 ? 3 : 0), "each payment calls back");
            require(w.entered() == 0 && w.viewed() == 0 && w.bounced() == 0, "allowed during a payment");
            require(number(a, "times()") == i + 1 && remote.refused() == 0, "state");
        }
        require(call(a, 0, go) && a.balance == 0 && tok.balanceOf(a) == 0, "the contract is stuck");
    }

    function test_a_payment_in_the_constructor() public {
        Wallet d = new Wallet();
        vm.deal(address(d), 5);
        address a = vm.computeCreateAddress(address(d), 1);
        bytes memory next = abi.encodeWithSignature("_reachp_1((uint256))", 0);
        w.set(Wallet.Act.Attack, a, only(next), "");
        require(d.deploy(code("early", abi.encode(uint256(0), address(w))), 5) == a, "address");
        gained(5);
        require(d.run(a, 0, next), "the contract is stuck");
    }

    // A Reach contract that is paid by another.
    function test_a_reach_contract_is_paid() public {
        address a = open();
        address b = openUntracked();
        require(call(a, 0, claimFor(b)) && b.balance == 1, "paid");
    }
}
