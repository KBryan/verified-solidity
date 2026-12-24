// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.26;

// Runs the Reach-emitted contracts (copied into src/ by run.sh) with tokens,
// remote contracts and children that call back while a step runs.
// No forge-std dependency: plain requires keep the scratch project offline.
import "./TestToken.sol";

/// The Foundry cheatcodes used, declared locally.
interface Vm {
    function getCode(string calldata) external returns (bytes memory);
    function deal(address, uint256) external;
    function computeCreateAddress(address, uint256) external pure returns (address);
}

/// Deploys at an address that the test can foresee.
contract Factory {
    function make(bytes memory code) external returns (address a) {
        assembly {
            a := create(0, add(code, 32), mload(code))
        }
    }

    function run(address a, bytes calldata data) external returns (bool ok) {
        (ok,) = a.call(data);
    }
}

/// Calls `app` whenever something calls it, and notes what it is allowed.
contract Attacker is Factory {
    address app;
    bytes data;
    string view_;
    // Which token's hook to use: any if zero.
    address only;
    bool sending;
    // Whether to revert if the call back is refused.
    bool strict;
    uint256 left;
    uint256 public tried;
    uint256 public entered;
    uint256 public viewed;
    uint256 public getters;
    uint256 public seen;

    receive() external payable {}

    function arm(address app_, bytes calldata data_, string calldata v, address only_, bool sending_, bool strict_)
        external
    {
        (app, data, view_, only, sending, strict) = (app_, data_, v, only_, sending_, strict_);
        // More than the program allows, and few enough that the money lasts.
        (left, tried, entered, viewed, getters, seen) = (8, 0, 0, 0, 0, 99);
    }

    function approve(TestToken t, address spender) external {
        t.approve(spender, 1000);
    }

    function run(bytes calldata d) external returns (bool ok) {
        (ok,) = app.call(d);
    }

    // From a token.
    function onToken(address token, bool sending_) external {
        if (sending_ == sending && (only == address(0) || only == token)) attack();
    }

    // From `Child`, and from `mixed`.
    function called() external {
        attack();
    }

    function f() external payable {
        if (only == address(this)) attack();
    }

    function attack() internal {
        if (left == 0) return;
        left--;
        tried++;
        (bool ok, bytes memory ret) = app.staticcall(abi.encodeWithSignature(view_));
        if (ok && ret.length == 32) {
            viewed++;
            seen = abi.decode(ret, (uint256));
        }
        (ok, ret) = app.staticcall(abi.encodeWithSignature("_reachCurrentState()"));
        if (ok && ret.length > 0) getters++;
        (ok, ret) = app.staticcall(abi.encodeWithSignature("_reachCurrentTime()"));
        if (ok && ret.length > 0) getters++;
        (ok, ret) = app.call(data);
        // A contract under construction has no code, and accepts anything.
        if (ok && app.code.length > 0) entered++;
        require(ok || !strict, "refused");
    }
}

contract TokensTest {
    Vm constant vm = Vm(0x7109709ECfa91a80626fF3989D68f67F5b1DD12D);
    address constant other = address(0xB0B);
    TestToken tok;
    TestToken tok2;
    Attacker x;

    receive() external payable {}

    function setUp() public {
        vm.deal(address(this), 1 ether);
        x = new Attacker();
        tok = new TestToken();
        tok2 = new TestToken();
        tok.mint(address(this), 1000);
        tok2.mint(address(this), 1000);
        tok.mint(address(x), 100);
    }

    function code(string memory name, bytes memory args) internal returns (bytes memory) {
        return abi.encodePacked(vm.getCode(string.concat("index.", name, ".sol:ReachContract")), args);
    }

    function create(string memory name, uint256 value, bytes memory args) internal returns (address a) {
        bytes memory c = code(name, args);
        assembly {
            a := create(value, add(c, 32), mload(c))
        }
        require(a != address(0), "deploy");
    }

    function call(address a, bytes memory data) internal returns (bool ok) {
        (ok,) = a.call(data);
    }

    function number(address a, string memory v) internal view returns (uint256) {
        (bool ok, bytes memory ret) = a.staticcall(abi.encodeWithSignature(v));
        require(ok, "a view is refused between steps");
        return abi.decode(ret, (uint256));
    }

    // `main`, holding 20 tokens.
    function open(TestToken.Returns r, bool hooks) internal returns (address a) {
        tok.set(TestToken.Returns.True, false);
        a = create("main", 0, abi.encode(uint256(0), address(tok)));
        tok.approve(a, 1000);
        x.approve(tok, a);
        require(call(a, abi.encodeWithSignature("_reachp_1((uint256))", 0)), "fund");
        tok.set(r, hooks);
    }

    function open() internal returns (address) {
        return open(TestToken.Returns.True, true);
    }

    bytes claim = abi.encodeWithSignature("claim()");
    bytes put = abi.encodeWithSignature("put()");
    bytes end = abi.encodeWithSignature("end()");
    // The step that is not an API.
    bytes numbered = abi.encodeWithSignature("_reachp_3((uint256,bool))", 0, false);

    // The attacker runs `first`, and `again` from inside it.
    function attack(address a, bytes memory first, bytes memory again, bool sending, bool strict) internal returns (bool) {
        x.arm(a, again, "claims()", address(0), sending, strict);
        return x.run(first);
    }

    function refused() internal view {
        require(x.tried() > 0, "nothing called back");
        require(x.entered() == 0, "the contract was entered again");
        require(x.viewed() == 0 && x.getters() == 0, "a view was read during a transfer");
    }

    // The contract can still be used to its end, and pays out the rest.
    function finish(address a, uint256 claims, uint256 held) internal {
        tok.set(TestToken.Returns.True, false);
        require(number(a, "claims()") == claims, "claims");
        require(tok.balanceOf(a) == held, "held");
        require(call(a, put), "put");
        uint256 before = tok.balanceOf(address(this));
        require(call(a, end), "the contract is stuck");
        require(tok.balanceOf(a) == 0 && tok.balanceOf(address(this)) == before + held + 1, "the rest");
        require(!call(a, claim), "claimed after the end");
    }

    function again() internal view returns (bytes[4] memory) {
        return [claim, put, end, numbered];
    }

    // The proof says at most three claims. Without the lock this pays nine.
    function test_a_recipient_cannot_claim_more_than_was_proved() public {
        address a = open();
        uint256 before = tok.balanceOf(address(x));
        require(attack(a, claim, claim, false, false), "the claim itself");
        refused();
        require(tok.balanceOf(address(x)) == before + 1, "paid more than one claim");
        require(attack(a, claim, claim, false, false), "the second claim");
        require(tok.balanceOf(address(x)) == before + 2, "paid more than two claims");
        finish(a, 2, 18);
    }

    function test_no_entry_point_runs_during_a_payout() public {
        for (uint256 i = 0; i < 4; i++) {
            address a = open();
            require(attack(a, claim, again()[i], false, false), "the claim itself");
            refused();
            finish(a, 1, 19);
        }
    }

    function test_no_entry_point_runs_during_a_payment() public {
        for (uint256 i = 0; i < 4; i++) {
            address a = open();
            require(attack(a, put, again()[i], true, false), "the payment itself");
            refused();
            finish(a, 0, 21);
        }
    }

    // A recipient that insists reverts its own step, and nothing else.
    function test_a_recipient_that_insists_gets_nothing() public {
        address a = open();
        require(!attack(a, claim, claim, false, true), "accepted");
        finish(a, 0, 20);
    }

    function test_several_transfers_in_one_step() public {
        address a = open();
        uint256 before = tok.balanceOf(address(x));
        // Called back from both, the first while the second is still due.
        require(attack(a, abi.encodeWithSignature("claimFor(address)", address(x)), claim, false, false), "claimFor");
        refused();
        require(x.tried() == 2, "called back twice");
        require(tok.balanceOf(address(x)) == before + 2, "paid");
        finish(a, 1, 18);
    }

    // The deployer, who is paid the rest in the step that ends the program,
    // calls back from that payout.
    function test_the_payout_of_the_last_step() public {
        for (uint256 i = 0; i < 4; i++) {
            tok.set(TestToken.Returns.True, false);
            address a = x.make(code("main", abi.encode(uint256(0), address(tok))));
            x.approve(tok, a);
            x.arm(a, again()[i], "claims()", address(0), false, false);
            require(x.run(abi.encodeWithSignature("_reachp_1((uint256))", 0)), "fund");
            tok.set(TestToken.Returns.True, true);
            uint256 before = tok.balanceOf(address(x));
            require(call(a, end), "end");
            refused();
            require(tok.balanceOf(a) == 0 && tok.balanceOf(address(x)) == before + 20, "the rest");
            require(!call(a, claim) && !call(a, put) && !call(a, end), "ran after the end");
            require(number(a, "_reachCurrentTime()") == 0, "a getter is refused after the end");
        }
    }

    function test_what_tokens_return() public {
        for (uint256 h = 0; h < 2; h++) {
            for (uint256 i = 0; i < 4; i++) {
                bool good = i < 2;
                address a = open(TestToken.Returns(i), h == 1);
                uint256 mine = tok.balanceOf(address(this));
                require(call(a, put) == good, "put");
                require(call(a, claim) == good, "claim");
                require(call(a, abi.encodeWithSignature("claimFor(address)", other)) == good, "claimFor");
                require(tok.balanceOf(address(this)) == (good ? mine + 1 : mine), "paid");
                finish(a, good ? 2 : 0, good ? 18 : 20);
            }
        }
    }

    function test_an_address_without_code_is_not_a_token() public {
        address a = create("main", 0, abi.encode(uint256(0), address(0xDEAD)));
        require(!call(a, abi.encodeWithSignature("_reachp_1((uint256))", 0)), "accepted");
    }

    function openMixed() internal returns (address a) {
        tok.set(TestToken.Returns.True, false);
        tok2.set(TestToken.Returns.True, false);
        a = create("mixed", 0, abi.encode(uint256(0), address(tok), address(tok2), address(x)));
        tok.approve(a, 1000);
        tok2.approve(a, 1000);
        require(call(a, abi.encodeWithSignature("_reachp_1((uint256))", 0)), "fund");
        tok.set(TestToken.Returns.True, true);
        tok2.set(TestToken.Returns.Nothing, true);
    }

    // A transfer before a remote call, the call, and a transfer after it.
    function test_transfers_around_a_remote_call() public {
        bytes memory go = abi.encodeWithSignature("go()");
        address[3] memory from = [address(tok), address(x), address(tok2)];
        for (uint256 i = 0; i < 3; i++) {
            address a = openMixed();
            x.arm(a, go, "times()", from[i], false, false);
            uint256 one = tok.balanceOf(address(x));
            uint256 two = tok2.balanceOf(address(x));
            require(x.run(go), "go");
            require(x.tried() == 1 && x.entered() == 0, "the contract was entered again");
            // As documented, views can be read during a remote call.
            require(x.viewed() == (i == 1 ? 1 : 0), "view");
            require(x.getters() == (i == 1 ? 2 : 0), "getters");
            if (i == 1) require(x.seen() == 0, "the state of before the step");
            require(tok.balanceOf(address(x)) == one + 1 && tok2.balanceOf(address(x)) == two + 1, "paid");
            require(number(a, "times()") == 1, "times");
            require(call(a, go) && call(a, go), "the contract is stuck");
            require(tok.balanceOf(a) == 0 && tok2.balanceOf(a) == 0, "the rest");
        }
    }

    // Without the lock this pays nine, for three that were proved.
    function test_a_child_cannot_call_its_maker_from_its_constructor() public {
        address a = create("children", 20, abi.encode(uint256(0), address(x)));
        bytes memory make = abi.encodeWithSignature("make()");
        x.arm(a, make, "made()", address(0), false, false);
        require(x.run(make), "make");
        refused();
        require(address(x).balance == 1 && a.balance == 19, "paid");
        require(number(a, "made()") == 1, "made");
        require(call(a, make) && call(a, make) && a.balance == 0, "the contract is stuck");
    }

    // Under construction there is no code to enter.
    function test_a_transfer_in_the_constructor() public {
        tok.set(TestToken.Returns.True, true);
        Factory f = new Factory();
        address a = vm.computeCreateAddress(address(f), 1);
        tok.mint(a, 5);
        uint256 before = tok.balanceOf(address(x));
        bytes memory next = abi.encodeWithSignature("_reachp_1((uint256))", 0);
        x.arm(a, next, "none()", address(0), false, false);
        require(f.make(code("early", abi.encode(uint256(0), address(tok), address(x)))) == a, "address");
        require(x.tried() == 1 && tok.balanceOf(address(x)) == before + 5, "nothing called back");
        require(number(a, "_reachCurrentTime()") == block.number, "state");
        require(f.run(a, next), "the contract is stuck");
    }

    // Burning and destroying Reach's own token.
    function test_a_token_of_its_own() public {
        address a = create("own", 0, abi.encode(uint256(0)));
        TestToken t = TestToken(vm.computeCreateAddress(a, 1));
        require(t.balanceOf(a) == 10, "supply");
        require(call(a, abi.encodeWithSignature("_reachp_1((uint256))", 0)), "burn");
        require(t.balanceOf(a) == 0 && t.balanceOf(address(this)) == 4, "burnt");
        t.approve(a, 4);
        require(call(a, abi.encodeWithSignature("_reachp_2((uint256))", 0)), "destroy");
    }
}
