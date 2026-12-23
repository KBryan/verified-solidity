// SPDX-License-Identifier: Apache-2.0
pragma solidity 0.8.26;

// Checks that each mistake is real, and that the corrected twin does not have
// it. A name with `stopped` marks a mistake that Solidity turns into a revert.

import {BadCalculator} from "../src/02-calculator/Bad.sol";
import {GoodCalculator} from "../src/02-calculator/Good.sol";
import {BadHealth} from "../src/03-health/Bad.sol";
import {GoodHealth} from "../src/03-health/Good.sol";
import {BadInventory} from "../src/04-inventory/Bad.sol";
import {GoodInventory} from "../src/04-inventory/Good.sol";
import {BadCoinToss} from "../src/05-coin-toss/Bad.sol";
import {GoodCoinToss} from "../src/05-coin-toss/Good.sol";
import {BadRps} from "../src/06-rock-paper-scissors/Bad.sol";
import {GoodRps} from "../src/06-rock-paper-scissors/Good.sol";
import {BadShop} from "../src/07-merchant-shop/Bad.sol";
import {GoodShop} from "../src/07-merchant-shop/Good.sol";
import {BadEscrow} from "../src/08-escrow/Bad.sol";
import {GoodEscrow} from "../src/08-escrow/Good.sol";
import {BadAuction} from "../src/09-auction/Bad.sol";
import {GoodAuction} from "../src/09-auction/Good.sol";
import {BadMultisig} from "../src/10-multisig-treasury/Bad.sol";
import {GoodMultisig} from "../src/10-multisig-treasury/Good.sol";
import {BadGranary} from "../src/11-village-granary/Bad.sol";
import {GoodGranary} from "../src/11-village-granary/Good.sol";
import {BadCoordination} from "../src/12-agent-coordination/Bad.sol";
import {GoodCoordination} from "../src/12-agent-coordination/Good.sol";
import {BadTreasury} from "../src/merchant-treasury/Bad.sol";
import {GoodTreasury} from "../src/merchant-treasury/Good.sol";
import {BadVault} from "../src/control/Bad.sol";
import {GoodVault} from "../src/control/Good.sol";

interface Vm {
    function deal(address who, uint256 balance) external;
    function prank(address sender) external;
    function roll(uint256 blockNumber) external;
    function load(address target, bytes32 slot) external view returns (bytes32);
    function expectRevert() external;
    function expectRevert(bytes calldata) external;
}

contract Thief {
    BadVault immutable vault;

    constructor(BadVault vault_) payable {
        vault = vault_;
        vault_.deposit{value: msg.value}();
    }

    function steal() external {
        vault.withdraw();
    }

    receive() external payable {
        if (address(vault).balance >= msg.value) vault.withdraw();
    }
}

contract MistakesTest {
    Vm constant vm = Vm(address(uint160(uint256(keccak256("hevm cheat code")))));
    address constant A = address(0xA11CE);
    address constant B = address(0xB0B);
    address constant C = address(0xCA401);
    uint256 constant MAX = type(uint256).max;

    function setUp() public {
        vm.deal(A, 100);
        vm.deal(B, 100);
        vm.deal(C, 100);
        vm.roll(1);
    }

    function eq(uint256 x, uint256 y) internal pure {
        require(x == y, "not equal");
    }

    function panic(uint256 code) internal pure returns (bytes memory) {
        return abi.encodeWithSignature("Panic(uint256)", code);
    }

    function test_02_stopped() public {
        BadCalculator bad = new BadCalculator();
        eq(new GoodCalculator().average(MAX, MAX), MAX);
        vm.expectRevert(panic(0x11));
        bad.average(MAX, MAX);
    }

    function test_03_health_goes_over_100() public {
        eq(new BadHealth().drink(50), 150);
        eq(new GoodHealth().drink(50), 100);
    }

    function test_04_a_sword_gives_nothing() public {
        (BadInventory bad, GoodInventory good) = (new BadInventory(), new GoodInventory());
        bad.takeSword(7);
        good.takeSword(7);
        eq(bad.points(), 0);
        eq(good.points(), 7);
    }

    // `private` does not hide the bit: Bob reads it from storage and wins.
    function test_05_bob_reads_the_bit() public {
        for (uint256 i = 0; i < 2; i++) {
            vm.deal(B, 100);
            vm.prank(A);
            BadCoinToss bad = new BadCoinToss{value: 10}(i == 1, 10);
            bool seen = uint256(vm.load(address(bad), 0)) & 1 == 1;
            vm.prank(B);
            bad.play{value: 10}(seen);
            eq(B.balance, 110);
        }
    }

    function test_05_the_twin_plays_out() public {
        vm.prank(A);
        GoodCoinToss good = new GoodCoinToss{value: 10}(keccak256(abi.encode(uint256(9), true)), 10, 20);
        vm.prank(B);
        good.play{value: 10}(false);
        vm.prank(A);
        good.open(9, true);
        eq(A.balance, 110);
    }

    function test_06_a_draw_keeps_a_stake() public {
        bytes32 commitment = keccak256(abi.encode(uint256(9), uint256(1)));
        vm.prank(A);
        BadRps bad = new BadRps{value: 10}(commitment, 10, 20);
        vm.prank(B);
        bad.play{value: 10}(1);
        vm.prank(A);
        bad.open(9, 1);
        eq(address(bad).balance, 10);
        vm.prank(A);
        GoodRps good = new GoodRps{value: 10}(commitment, 10, 20);
        vm.prank(B);
        good.play{value: 10}(1);
        vm.prank(A);
        good.open(9, 1);
        eq(address(good).balance, 0);
    }

    function test_07_stopped() public {
        vm.prank(A);
        BadShop bad = new BadShop(1, 5);
        vm.prank(A);
        GoodShop good = new GoodShop(1, 5);
        vm.prank(B);
        eq(good.buy{value: 1}(5), 0);
        vm.prank(B);
        vm.expectRevert(panic(0x11));
        bad.buy{value: 1}(6);
    }

    function test_08_the_deposit_is_stuck() public {
        vm.prank(A);
        BadEscrow bad = new BadEscrow{value: 10}(B, 10);
        vm.prank(A);
        GoodEscrow good = new GoodEscrow{value: 10}(B, 10);
        vm.roll(10);
        bad.expire();
        good.expire();
        eq(address(bad).balance, 10);
        eq(address(good).balance, 0);
        vm.prank(A);
        vm.expectRevert();
        bad.decide(false);
    }

    function test_09_the_loser_is_not_repaid() public {
        vm.prank(A);
        BadAuction bad = new BadAuction(1, 10);
        vm.prank(A);
        GoodAuction good = new GoodAuction(1, 10);
        vm.prank(B);
        bad.bid{value: 10}();
        vm.prank(C);
        bad.bid{value: 20}();
        eq(B.balance, 90);
        vm.prank(B);
        good.bid{value: 10}();
        vm.prank(C);
        good.bid{value: 20}();
        eq(B.balance, 90);
        vm.roll(10);
        bad.close();
        good.close();
        eq(address(bad).balance, 10);
        eq(address(good).balance, 0);
    }

    function test_10_one_owner_is_enough() public {
        BadMultisig bad = new BadMultisig(A, B, C);
        GoodMultisig good = new GoodMultisig(A, B, C);
        bad.deposit{value: 10}();
        good.deposit{value: 10}();
        vm.prank(A);
        bad.propose(A, 10);
        vm.prank(A);
        bad.approve(1, A, 10);
        eq(A.balance, 110);
        vm.prank(A);
        good.propose(A, 10);
        vm.prank(A);
        vm.expectRevert("a different owner approves");
        good.approve(1, A, 10);
        vm.prank(B);
        good.approve(1, A, 10);
        eq(A.balance, 120);
    }

    function test_11_stopped() public {
        BadGranary bad = new BadGranary();
        GoodGranary good = new GoodGranary();
        good.join();
        eq(good.ration(), 1000);
        vm.expectRevert(panic(0x12));
        bad.ration();
    }

    function test_12_paid_before_accepting() public {
        BadCoordination bad = new BadCoordination{value: 20}(A, B, 10, 10);
        GoodCoordination good = new GoodCoordination{value: 20}(A, B, 10, 10);
        bad.execute();
        eq(A.balance, 110);
        vm.expectRevert("both workers must accept first");
        good.execute();
        vm.prank(A);
        good.accept();
        vm.prank(B);
        good.accept();
        good.execute();
        eq(A.balance, 120);
    }

    function test_treasury_stopped() public {
        vm.prank(A);
        BadTreasury bad = new BadTreasury();
        vm.prank(A);
        GoodTreasury good = new GoodTreasury();
        bad.pay{value: 10}();
        good.pay{value: 10}();
        vm.prank(A);
        good.spend(10);
        eq(A.balance, 110);
        // Even with ether that `treasury` does not count.
        vm.deal(address(bad), 50);
        vm.prank(A);
        vm.expectRevert(panic(0x11));
        bad.spend(11);
    }

    function test_control_reentrancy() public {
        BadVault bad = new BadVault();
        vm.prank(A);
        bad.deposit{value: 50}();
        Thief thief = new Thief{value: 10}(bad);
        thief.steal();
        eq(address(thief).balance, 60);
        GoodVault good = new GoodVault();
        vm.prank(A);
        good.deposit{value: 50}();
        vm.prank(A);
        good.withdraw();
        eq(A.balance, 50);
    }
}
