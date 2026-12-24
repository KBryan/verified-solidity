// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.0;

interface ICalled {
    function called() external;
}

/// Calls a contract while it is being made.
contract Child {
    constructor(address to) {
        ICalled(to).called();
    }
}
