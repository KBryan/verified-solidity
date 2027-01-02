// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.26;

import {ReachContract as Safe, T6 as SafeArgs} from "../src/Safe.sol";

interface Vm {
    function deal(address who, uint256 balance) external;
    function startPrank(address sender) external;
    function stopPrank() external;
}

// The Owner puts in 1 ether, and a saver adds 9. So the Owner can take 1.
contract SafeTest {
    Vm constant vm = Vm(address(uint160(uint256(keccak256("hevm cheat code")))));
    address payable constant owner = payable(address(0xA11CE));
    address payable constant saver = payable(address(0xB0B));
    Safe safe;

    function setUp() public {
        vm.deal(owner, 1 ether);
        vm.deal(saver, 9 ether);
        vm.startPrank(owner);
        safe = new Safe{value: 1 ether}(SafeArgs(0, 1 ether));
        vm.stopPrank();
        vm.startPrank(saver);
        safe.Saver_add{value: 9 ether}(9 ether);
        vm.stopPrank();
    }

    function test_owner_takes_only_what_the_owner_has() public {
        vm.startPrank(owner);
        for (uint256 i = 0; i < 10; i++) {
            (bool ok,) = address(safe).call(abi.encodeCall(safe.Holder_take, (1 ether)));
            if (i == 0) require(ok, "the Owner cannot take what the Owner has");
        }
        vm.stopPrank();
        require(owner.balance == 1 ether, "the Owner took the savings of others");
    }

    function test_view_shows_the_current_entry() public {
        vm.startPrank(owner);
        safe.Holder_take(1 ether);
        vm.stopPrank();
        require(safe.Safe_ofOwner() == 0, "the view shows an old entry");
    }
}
