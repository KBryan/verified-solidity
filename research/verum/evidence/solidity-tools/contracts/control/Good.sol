// SPDX-License-Identifier: Apache-2.0
pragma solidity 0.8.26;

contract GoodVault {
    mapping(address => uint256) public balances;

    function deposit() external payable {
        balances[msg.sender] += msg.value;
    }

    function withdraw() external {
        uint256 amount = balances[msg.sender];
        require(amount > 0, "nothing to withdraw");
        balances[msg.sender] = 0;
        payable(msg.sender).transfer(amount);
        //@ assert(balances[msg.sender] == 0);
    }
}
