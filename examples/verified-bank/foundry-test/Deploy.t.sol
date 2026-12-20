// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.26;

// Checks what the verifier does not: that each account is kept correctly.
// No forge-std dependency: plain requires keep the scratch project offline.
import {ReachContract, T3} from "../src/index.main.sol";

interface Vm {
    function deal(address who, uint256 balance) external;
    function prank(address sender) external;
}

contract BankTest {
    Vm constant vm = Vm(address(uint160(uint256(keccak256("hevm cheat code")))));
    address payable constant alice = payable(address(0xA11CE));
    address payable constant bob = payable(address(0xB0B));

    function testFuzz_accounts(uint96 a, uint96 b, uint96 w) public {
        uint256 dA = uint256(a) + 1;
        uint256 dB = uint256(b) + 1;
        uint256 out = uint256(w) % (dA + 1);
        ReachContract bank = new ReachContract(T3(0));
        vm.deal(alice, dA);
        vm.deal(bob, dB);
        vm.prank(alice);
        bank.Saver_deposit{value: dA}(dA);
        vm.prank(bob);
        bank.Saver_deposit{value: dB}(dB);

        vm.prank(alice);
        require(bank.Saver_withdraw(out) == dA - out, "returned balance");
        require(bank.Bank_savedBy(alice) == dA - out, "alice is debited");
        require(bank.Bank_savedBy(bob) == dB, "bob is untouched");
        require(alice.balance == out, "alice is paid");
        require(address(bank).balance == bank.Bank_total(), "total");

        vm.prank(alice);
        (bool ok,) = address(bank).call(abi.encodeWithSignature("Saver_withdraw(uint256)", dA - out + 1));
        require(!ok, "no withdrawal beyond the account");
    }
}
