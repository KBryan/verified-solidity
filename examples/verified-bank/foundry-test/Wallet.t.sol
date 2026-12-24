// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.26;

// Savers whose wallets write to storage, or call back, when they are paid.
import "./Wallet.sol";

interface VmCode {
    function getCode(string calldata) external returns (bytes memory);
    function deal(address, uint256) external;
}

contract BankWalletTest {
    VmCode constant vm = VmCode(0x7109709ECfa91a80626fF3989D68f67F5b1DD12D);
    Wallet w;
    Wallet other;
    address bank;

    function setUp() public {
        (w, other) = (new Wallet(), new Wallet());
        bank = w.deploy(abi.encodePacked(vm.getCode("index.main.sol:ReachContract"), abi.encode(uint256(0))), 0);
        vm.deal(address(w), 10);
        vm.deal(address(other), 90);
        require(w.run(bank, 10, deposit(10)) && other.run(bank, 90, deposit(90)), "deposit");
    }

    function deposit(uint256 x) internal pure returns (bytes memory) {
        return abi.encodeWithSignature("Saver_deposit(uint256)", x);
    }

    function withdraw(uint256 x) internal pure returns (bytes memory) {
        return abi.encodeWithSignature("Saver_withdraw(uint256)", x);
    }

    function test_a_wallet_that_needs_gas_can_withdraw() public {
        w.set(Wallet.Act.Store);
        require(w.run(bank, 0, withdraw(10)) && w.received() == 1 && address(w).balance == 10, "withdraw");
    }

    // The classic attack: withdraw again before the account is debited.
    function test_a_saver_cannot_withdraw_twice() public {
        bytes[] memory again = new bytes[](2);
        (again[0], again[1]) = (withdraw(10), deposit(0));
        w.set(Wallet.Act.Attack, bank, again, "Bank_total()");
        require(w.run(bank, 0, withdraw(10)), "withdraw");
        require(w.tried() == 1 && w.entered() == 0 && w.viewed() == 0, "entered again");
        require(address(w).balance == 10 && bank.balance == 90, "paid");
        w.set(Wallet.Act.Take);
        require(!w.run(bank, 0, withdraw(1)) && other.run(bank, 0, withdraw(90)) && bank.balance == 0, "the rest");
    }

    // One who cannot be paid blocks only themselves.
    function test_a_saver_who_refuses_keeps_their_account() public {
        w.set(Wallet.Act.Refuse);
        require(!w.run(bank, 0, withdraw(10)), "paid");
        require(other.run(bank, 0, withdraw(90)), "another saver is blocked");
        w.set(Wallet.Act.Take);
        require(w.run(bank, 0, withdraw(10)) && address(w).balance == 10, "the money is still there");
    }
}
