// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.26;

// What the verifier proves of `muldiv` must hold of the contract, for products
// that wrap as well. No forge-std dependency: plain requires keep the scratch
// project offline.
import {ReachContract as Bank, T2 as BankArgs} from "../src/index.main.sol";
import {ReachContract as Guard, T2 as GuardArgs} from "../src/index.guard.sol";
import {ReachContract as Safe, T2 as SafeArgs} from "../src/index.safe.sol";

interface Vm {
    function deal(address who, uint256 balance) external;
    function prank(address sender) external;
}

contract MuldivTest {
    Vm constant vm = Vm(address(uint160(uint256(keccak256("hevm cheat code")))));
    address payable constant victim = payable(address(0xA11CE));
    address payable constant thief = payable(address(0xB0B));
    uint256 constant MAX = type(uint256).max;

    function newBank() internal returns (Bank bank) {
        bank = new Bank(BankArgs(0));
        vm.deal(victim, 10 ether);
        vm.prank(victim);
        bank.Saver_deposit{value: 10 ether}(10 ether);
    }

    function refused(Bank bank, uint256 value, bytes memory data) internal returns (bool) {
        vm.prank(thief);
        (bool ok,) = address(bank).call{value: value}(data);
        return !ok;
    }

    // 2^255 * 2 wraps to 0, so these shares would be free.
    function test_no_free_shares() public {
        Bank bank = newBank();
        require(refused(bank, 0, abi.encodeCall(bank.Saver_deposit, (2 ** 255))), "free shares");
        // The first product that wraps, at the price that it wraps to
        require(refused(bank, 0, abi.encodeCall(bank.Saver_deposit, (MAX / 2 + 1))), "one too many");
        require(bank.Bank_sharesOf(thief) == 0, "no shares");
        require(refused(bank, 0, abi.encodeCall(bank.Saver_withdraw, (10 ether))), "theft");
        vm.prank(victim);
        bank.Saver_withdraw(10 ether);
        require(victim.balance == 10 ether && address(bank).balance == 0, "the victim is paid");
    }

    // Whatever is deposited and paid, no share is credited that was not paid.
    function testFuzz_shares_are_paid(uint256 n, uint96 paid, bool exact) public {
        Bank bank = newBank();
        if (exact) n = paid;
        vm.deal(thief, paid);
        bool no = refused(bank, paid, abi.encodeCall(bank.Saver_deposit, (n)));
        require(no == (n != paid), "accepted if, and only if, it is paid");
        require(bank.Bank_sharesOf(thief) == (no ? 0 : paid), "credited what was paid");
        require(address(bank).balance == 10 ether + bank.Bank_sharesOf(thief), "backed");
    }

    function accepts(uint256 x, uint256 y) internal returns (bool) {
        try new Guard(GuardArgs(0, x, y)) returns (Guard g) {
            require(g.V_quotient() == x * y / 7, "the quotient");
            return true;
        } catch {
            return false;
        }
    }

    function test_guard_limits() public {
        require(accepts(MAX / 2, 2), "the largest that fits");
        require(!accepts(MAX / 2 + 1, 2), "one more");
        require(!accepts(2 ** 255, 2), "wraps to 0");
        require(accepts(MAX, 1), "all of UInt");
        require(accepts(MAX, 0) && accepts(0, MAX / 3) && accepts(0, 0), "zero");
        require(!accepts(0, MAX / 3 + 1), "the second product, one more");
    }

    // `verifyMuldiv` accepts exactly the products that fit.
    function testFuzz_guard(uint256 x, uint256 y, uint8 s, uint8 t) public {
        (x, y) = (x >> s, y >> t);
        bool fits;
        unchecked { fits = y == 0 || ((x * y) / y == x && (3 * y) / y == 3); }
        require(accepts(x, y) == fits, "fits");
    }

    // `safeMuldiv(x, y, x)` is `y`, also if `x * y` would wrap, except that
    // nothing can be divided by 0.
    function testFuzz_safe_divisor(uint256 x, uint256 y) public {
        if (x != 0) require(new Safe(SafeArgs(0, x, y)).V_quotient() == y, "the quotient");
        try new Safe(SafeArgs(0, 0, y)) {
            revert("divided by zero");
        } catch {}
    }
}
