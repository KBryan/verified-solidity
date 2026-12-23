// SPDX-License-Identifier: Apache-2.0
pragma solidity 0.8.26;

contract BadVault {
    mapping(address => uint256) public balances;

    function deposit() external payable {
        balances[msg.sender] += msg.value;
    }

    function withdraw() external {
        uint256 amount = balances[msg.sender];
        require(amount > 0, "nothing to withdraw");
        (bool ok,) = msg.sender.call{value: amount}("");
        require(ok, "refused");
        balances[msg.sender] = 0;
        //@ assert(balances[msg.sender] == 0);
    }
}
