// SPDX-License-Identifier: Apache-2.0
pragma solidity 0.8.26;

// Runs the code of another contract, which its admin can change (EIP-1967).
contract Proxy {
    bytes32 constant IMPLEMENTATION = bytes32(uint256(keccak256("eip1967.proxy.implementation")) - 1);
    address immutable admin = msg.sender;

    constructor(address implementation) {
        set(implementation);
    }

    function upgradeTo(address implementation) external {
        require(msg.sender == admin, "only the admin");
        set(implementation);
    }

    function set(address implementation) private {
        bytes32 slot = IMPLEMENTATION;
        assembly {
            sstore(slot, implementation)
        }
    }

    fallback() external payable {
        bytes32 slot = IMPLEMENTATION;
        assembly {
            calldatacopy(0, 0, calldatasize())
            let ok := delegatecall(gas(), sload(slot), 0, calldatasize(), 0, 0)
            returndatacopy(0, 0, returndatasize())
            if iszero(ok) { revert(0, returndatasize()) }
            return(0, returndatasize())
        }
    }
}
