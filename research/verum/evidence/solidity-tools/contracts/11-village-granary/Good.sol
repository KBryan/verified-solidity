// SPDX-License-Identifier: Apache-2.0
pragma solidity 0.8.26;

contract GoodGranary {
    uint256 members;

    function join() external returns (uint256) {
        return ++members;
    }

    function ration() external view returns (uint256) {
        require(members > 0, "nobody to share with");
        //@ assert(members > 0);
        return 1000 / members;
    }
}
