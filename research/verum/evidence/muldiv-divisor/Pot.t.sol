// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.26;

import {ReachContract as Pot, T0 as PotArgs} from "../src/Pot.sol";

interface Vm {
    function deal(address who, uint256 balance) external;
    function prank(address sender) external;
}

// Nobody holds a share, so `supply` is 0, and `shares * pot / supply` has no
// result. In Solidity that division reverts.
contract PotTest {
    Vm constant vm = Vm(address(uint160(uint256(keccak256("hevm cheat code")))));
    address payable constant donor = payable(address(0xA11CE));
    address payable constant stranger = payable(address(0xB0B));

    function test_stranger_without_shares_takes_nothing() public {
        Pot pot = new Pot(PotArgs(0));
        vm.deal(donor, 10 ether);
        vm.prank(donor);
        pot.Anyone_donate{value: 10 ether}(10 ether);
        vm.prank(stranger);
        (bool ok,) = address(pot).call(abi.encodeCall(pot.Anyone_takeAll, ()));
        require(!ok && stranger.balance == 0, "a stranger with no shares took the pot");
    }

}
