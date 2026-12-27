// SPDX-License-Identifier: Apache-2.0
pragma solidity 0.8.26;

// Allows an account to call again while it is paid, which is correct here: what
// it had is taken off before the payment.
contract AllowsVault {
    mapping(address => uint256) public balances;

    function deposit() external payable {
        balances[msg.sender] += msg.value;
    }

    function withdraw() external {
        uint256 amount = balances[msg.sender];
        require(amount > 0, "nothing to withdraw");
        balances[msg.sender] = 0;
        (bool ok,) = msg.sender.call{value: amount}("");
        require(ok, "refused");
    }
}
