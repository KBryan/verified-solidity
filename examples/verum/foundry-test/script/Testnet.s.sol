// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.26;

// The steps of scripts/verum-testnet.sh that sign with AA_DEPLOYER_KEY. Each
// checks the chain itself, before it signs, because the name of an RPC URL
// says nothing about the chain behind it. The key is read from the
// environment, so that it is never a command argument.

interface Vm {
    function addr(uint256 key) external pure returns (address);
    function envAddress(string calldata name) external view returns (address);
    function envUint(string calldata name) external view returns (uint256);
    function getCode(string calldata artifact) external view returns (bytes memory);
    function startBroadcast(uint256 key) external;
    function stopBroadcast() external;
}

interface Hello {
    function Hello_greeting() external view returns (bytes12);
    function Guest_wave() external payable returns (uint256);
}

interface L1StandardBridge {
    function OTHER_BRIDGE() external view returns (address);
    function bridgeETHTo(address to, uint32 minGasLimit, bytes calldata extraData) external payable;
}

abstract contract Testnet {
    Vm constant vm = Vm(address(uint160(uint256(keccak256("hevm cheat code")))));

    modifier onBaseSepolia() {
        require(block.chainid == 84532, "wrong chain: this step needs Base Sepolia (84532)");
        _;
    }

    modifier onEthereumSepolia() {
        require(block.chainid == 11155111, "wrong chain: this step needs Ethereum Sepolia (11155111)");
        _;
    }

    function key() internal view returns (uint256) {
        return vm.envUint("AA_DEPLOYER_KEY");
    }
}

// Signs nothing: names the account the key controls.
contract Signer is Testnet {
    function run() external view returns (address signer) {
        return vm.addr(key());
    }
}

contract Deploy is Testnet {
    function run() external onBaseSepolia returns (address app) {
        // The constructor's one argument is the time it expects; 0 means any.
        bytes memory code = abi.encodePacked(vm.getCode("app.sol:ReachContract"), abi.encode(uint256(0)));
        vm.startBroadcast(key());
        assembly {
            app := create(0, add(code, 0x20), mload(code))
        }
        vm.stopBroadcast();
        require(app != address(0), "the constructor reverted");
    }
}

contract Wave is Testnet {
    function run() external onBaseSepolia {
        address app = vm.envAddress("VERUM_APP");
        require(app.code.length > 0, "there is no contract at this address");
        require(Hello(app).Hello_greeting() == "Hello, Verum", "this contract is not examples/verum/01-hello");
        vm.startBroadcast(key());
        uint256 answer = Hello(app).Guest_wave();
        vm.stopBroadcast();
        require(answer == 42, "the answer is not 42");
    }
}

contract Fund is Testnet {
    // https://docs.base.org/base-chain/network-information/base-contracts
    L1StandardBridge constant bridge = L1StandardBridge(0xfd0Bf71F60660E2f608ed56e1659C450eB113120);

    function run() external onEthereumSepolia {
        require(bridge.OTHER_BRIDGE() == 0x4200000000000000000000000000000000000010, "not the Base Sepolia bridge");
        address signer = vm.addr(key());
        vm.startBroadcast(key());
        bridge.bridgeETHTo{value: 0.01 ether}(signer, 200000, "");
        vm.stopBroadcast();
    }
}
