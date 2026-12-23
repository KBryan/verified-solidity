// SPDX-License-Identifier: Apache-2.0
pragma solidity 0.8.26;

contract GoodTreasury {
    address immutable merchant = msg.sender;
    uint256 public treasury;

    function pay() external payable returns (uint256) {
        treasury += msg.value;
        return treasury;
    }

    function spend(uint256 amount) external returns (uint256) {
        require(msg.sender == merchant, "only the merchant");
        require(amount <= treasury, "not enough in the treasury");
        //@ assert(amount <= treasury);
        treasury -= amount;
        payable(merchant).transfer(amount);
        return treasury;
    }
}
