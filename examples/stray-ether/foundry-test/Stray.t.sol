// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.26;

// Runs the Reach-emitted contracts (copied into src/ by run.sh) to check which
// ETH they accept from outside their own functions. run.sh sets `isolate`, so
// that each call is a transaction of its own: otherwise storage would already
// be warm, and the tests with 2,300 gas would prove nothing.
// No forge-std dependency: plain requires keep the scratch project offline.

/// The Foundry cheatcodes used, declared locally.
interface Vm {
    function getCode(string calldata) external returns (bytes memory);
    function deal(address, uint256) external;
}

contract Forcer {
    constructor(address payable to) payable {
        selfdestruct(to);
    }
}

/// Pays as Solidity's `.transfer` does, with 2,300 gas.
contract Payer {
    function pay(address payable to) external payable {
        to.transfer(msg.value);
    }
}

/// The remote contract. `f` is called without a bill; `g` and a raw call may
/// bring ETH back.
contract Callee {
    enum Act {
        Nothing,
        Transfer, // 2,300 gas
        TransferTwice,
        ByAnother, // 2,300 gas, from another contract
        ZeroWei,
        WithData,
        WrongName, // no ETH
        WrongNameWithEth,
        OwnFunction, // an entry point of the program
        OwnFunctionWithEth,
        Forced,
        Offer // tries to send ETH, and goes on if it is refused
    }

    Act public inF;
    Act public inG;
    Payer immutable payer = new Payer();

    constructor() payable {}

    function set(Act f_, Act g_) external {
        (inF, inG) = (f_, g_);
    }

    function f() external payable {
        act(inF);
    }

    function g() external payable {
        act(inG);
    }

    // A raw call with no data arrives here.
    receive() external payable {
        act(inG);
    }

    function act(Act a) internal {
        address payable c = payable(msg.sender);
        bool ok = true;
        if (a == Act.Transfer) {
            c.transfer(5);
        } else if (a == Act.TransferTwice) {
            c.transfer(2);
            c.transfer(3);
        } else if (a == Act.ByAnother) {
            payer.pay{value: 5}(c);
        } else if (a == Act.ZeroWei) {
            c.transfer(0);
        } else if (a == Act.WithData) {
            (ok,) = c.call{value: 5}(hex"01");
        } else if (a == Act.WrongName) {
            (ok,) = c.call(abi.encodeWithSignature("onTokenTransfer(address,uint256,bytes)", c, 1, ""));
        } else if (a == Act.WrongNameWithEth) {
            (ok,) = c.call{value: 5}(abi.encodeWithSignature("noSuchFunction()"));
        } else if (a == Act.OwnFunction) {
            // Once is enough: only the lock may refuse this.
            (inF, inG) = (Act.Nothing, Act.Nothing);
            (ok,) = c.call(abi.encodeWithSignature("quiet()"));
        } else if (a == Act.OwnFunctionWithEth) {
            (ok,) = c.call{value: 5}(abi.encodeWithSignature("quiet()"));
        } else if (a == Act.Forced) {
            new Forcer{value: 5}(c);
        } else if (a == Act.Offer) {
            (bool taken,) = c.call{value: 5}("");
            taken;
        }
        require(ok, "refused");
    }
}

contract StrayTest {
    Vm constant vm = Vm(0x7109709ECfa91a80626fF3989D68f67F5b1DD12D);
    Callee callee;
    Payer payer;

    receive() external payable {}

    function setUp() public {
        vm.deal(address(this), 1 ether);
        callee = new Callee{value: 1000}();
        payer = new Payer();
    }

    function create(string memory name, uint256 value, bytes memory args) internal returns (address a) {
        bytes memory code = abi.encodePacked(vm.getCode(string.concat(name, ".sol:ReachContract")), args);
        assembly {
            a := create(value, add(code, 0x20), mload(code))
        }
        require(a != address(0), "deploy");
        require(a.code.length > 0, "no code");
    }

    function open(string memory name) internal returns (address) {
        return create(name, 0, abi.encode(uint256(0), address(callee)));
    }

    function call(address a, uint256 value, bytes memory data) internal returns (bool ok, bytes memory ret) {
        (ok, ret) = a.call{value: value}(data);
    }

    function api(address a, string memory sig) internal returns (bool ok, uint256 r) {
        bytes memory ret;
        (ok, ret) = call(a, 0, abi.encodeWithSignature(sig));
        if (ok) r = abi.decode(ret, (uint256));
    }

    function plain(address a, uint256 value) internal returns (bool ok) {
        (ok,) = call(a, value, "");
    }

    function with2300(address a, uint256 value) internal returns (bool ok) {
        (ok,) = address(payer).call{value: value}(abi.encodeCall(Payer.pay, (payable(a))));
    }

    // Nothing but the program's functions is accepted now.
    function closed(address a) internal {
        uint256 held = a.balance;
        require(!plain(a, 7), "plain ETH was accepted");
        require(!with2300(a, 7), "plain ETH with 2,300 gas was accepted");
        unknown(a);
        require(a.balance == held, "the balance changed");
    }

    function unknown(address a) internal {
        for (uint256 v = 0; v < 8; v += 7) {
            (bool ok,) = call(a, v, abi.encodeWithSignature("noSuchFunction(uint256)", 7));
            require(!ok, "an unknown function was accepted");
            // Too short to name a function.
            (ok,) = call(a, v, hex"01");
            require(!ok, "short data was accepted");
        }
    }

    function force(address a) internal {
        new Forcer{value: 7}(payable(a));
    }

    // One call of `sig` on a new contract, between checks that it is closed.
    function once(string memory sig, Callee.Act f, Callee.Act g) internal returns (bool ok, uint256 r, uint256 held) {
        address a = open("index.main");
        callee.set(f, g);
        closed(a);
        (ok, r) = api(a, sig);
        held = a.balance;
        closed(a);
        // Nor does the call leave the contract locked.
        callee.set(Callee.Act.Nothing, Callee.Act.Nothing);
        (bool again,) = api(a, "quiet()");
        require(again, "locked");
    }

    function accepts(string memory sig, Callee.Act f, Callee.Act g, uint256 result, uint256 held) internal {
        (bool ok, uint256 r, uint256 h) = once(sig, f, g);
        require(ok, "the call was refused");
        require(r == result, "result");
        require(h == held, "held");
    }

    function refuses(string memory sig, Callee.Act f, Callee.Act g) internal {
        (bool ok,, uint256 h) = once(sig, f, g);
        require(!ok, "the call was accepted");
        require(h == 0, "held");
    }

    // The ways in which ETH may come back.
    function returned() internal pure returns (Callee.Act[4] memory) {
        return [Callee.Act.Transfer, Callee.Act.TransferTwice, Callee.Act.ByAnother, Callee.Act.Forced];
    }

    // What no call may do.
    function never() internal pure returns (Callee.Act[5] memory) {
        return [
            Callee.Act.WithData,
            Callee.Act.WrongName,
            Callee.Act.WrongNameWithEth,
            Callee.Act.OwnFunction,
            Callee.Act.OwnFunctionWithEth
        ];
    }

    Callee.Act constant nothing = Callee.Act.Nothing;

    function test_withBill_counts_what_comes_back() public {
        accepts("withBill()", nothing, nothing, 0, 0);
        accepts("withBill()", nothing, Callee.Act.ZeroWei, 0, 0);
        for (uint256 i = 0; i < 4; i++) accepts("withBill()", nothing, returned()[i], 5, 5);
        for (uint256 i = 0; i < 5; i++) refuses("withBill()", nothing, never()[i]);
    }

    function test_bill_takes_the_exact_amount() public {
        for (uint256 i = 0; i < 4; i++) accepts("bill()", nothing, returned()[i], 0, 5);
        refuses("bill()", nothing, nothing);
        for (uint256 i = 0; i < 5; i++) refuses("bill()", nothing, never()[i]);
    }

    // A raw call says that the callee failed, and the program goes on.
    function test_rawCall_counts_what_comes_back() public {
        accepts("raw()", nothing, nothing, 1, 0);
        accepts("raw()", nothing, Callee.Act.ZeroWei, 1, 0);
        accepts("raw()", nothing, Callee.Act.Transfer, 1, 5);
        accepts("raw()", nothing, Callee.Act.TransferTwice, 1, 5);
        accepts("raw()", nothing, Callee.Act.ByAnother, 1, 5);
        for (uint256 i = 0; i < 5; i++) accepts("raw()", nothing, never()[i], 0, 0);
    }

    function test_a_call_without_a_bill_takes_nothing() public {
        accepts("quiet()", nothing, nothing, 0, 0);
        accepts("quiet()", Callee.Act.ZeroWei, nothing, 0, 0);
        // The callee's ETH is refused on arrival, not only by the check afterwards.
        accepts("quiet()", Callee.Act.Offer, nothing, 0, 0);
        accepts("both()", Callee.Act.Offer, Callee.Act.Transfer, 5, 5);
        for (uint256 i = 0; i < 4; i++) refuses("quiet()", returned()[i], nothing);
        for (uint256 i = 0; i < 5; i++) refuses("quiet()", never()[i], nothing);
    }

    // The exception for one call does not reach the next one in the same step.
    function test_the_exception_ends_with_its_call() public {
        accepts("both()", nothing, Callee.Act.Transfer, 5, 5);
        for (uint256 i = 0; i < 4; i++) refuses("both()", returned()[i], Callee.Act.Transfer);
    }

    function test_a_program_that_takes_no_eth_is_always_closed() public {
        address a = open("index.quiet");
        closed(a);
        callee.set(Callee.Act.ZeroWei, nothing);
        (bool ok,) = api(a, "quiet()");
        require(ok, "zero wei from the callee was refused");
        callee.set(Callee.Act.Transfer, nothing);
        (ok,) = api(a, "quiet()");
        require(!ok, "ETH from the callee was accepted");
        closed(a);
        force(a);
        require(a.balance == 7, "forced");
        (ok,) = api(a, "end()");
        require(ok, "end");
        closed(a);
        require(a.balance == 7, "forced ETH stays");
        force(a);
        require(a.balance == 14, "forced after the end");
    }

    function test_forced_eth_is_not_counted() public {
        address a = open("index.main");
        force(a);
        callee.set(nothing, Callee.Act.Transfer);
        (bool ok, uint256 r) = api(a, "withBill()");
        require(ok && r == 5 && a.balance == 12, "forced ETH was counted");
        closed(a);
    }

    // The contract has no code yet, so the network accepts anything.
    function test_known_limit_eth_with_data_arrives_during_deployment() public {
        callee.set(nothing, Callee.Act.WithData);
        address a = open("index.early");
        require(a.balance == 5, "held");
        closed(a);
        uint256 before = address(this).balance;
        (bool ok,) = call(a, 0, abi.encodeWithSignature("_reachp_1((uint256))", 0));
        require(ok && a.balance == 0 && address(this).balance == before + 5, "paid out");
        closed(a);
    }

    function test_getUntrackedFunds_takes_eth_until_the_end() public {
        address a = open("index.untracked");
        require(plain(a, 7) && with2300(a, 7) && plain(a, 0), "refused");
        unknown(a);
        (bool ok, uint256 r) = api(a, "sweep()");
        require(ok && r == 14 && a.balance == 0, "sweep");

        callee.set(Callee.Act.Transfer, nothing);
        (ok,) = api(a, "quiet()");
        require(!ok, "a call without a bill brought ETH");

        require(with2300(a, 7), "refused after a sweep");
        force(a);
        (ok, r) = api(a, "sweep()");
        require(ok && r == 14 && a.balance == 0, "second sweep");

        (ok,) = api(a, "end()");
        require(ok, "end");
        closed(a);
        require(!plain(a, 0), "ended");
        force(a);
        require(a.balance == 7, "forced");
    }

    // examples/getUntrackedFunds1 and 2, as their frontends use them.
    function test_the_getUntrackedFunds_examples() public {
        address a = create("getUntrackedFunds1", 0, abi.encode(uint256(0)));
        sweeps(a, 50);
        a = create("getUntrackedFunds2", 9, abi.encode(uint256(0), uint256(9)));
        sweeps(a, 59);
    }

    function sweeps(address a, uint256 paid) internal {
        require(with2300(a, 50), "refused");
        uint256 before = address(this).balance;
        (bool ok,) = call(a, 0, abi.encodeWithSignature("_reachp_1((uint256))", 0));
        require(ok && a.balance == 0 && address(this).balance == before + paid, "sweep");
        closed(a);
    }
}
