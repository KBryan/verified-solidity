// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.26;

// Deploys the Reach-emitted contract (copied into src/ by run.sh), calls
// fill(100) and checks the map entries and the `wrote` events against what
// one copy of the loop body per element would do.
// The constructor's argument is the struct (uint256 time).
import {ReachContract} from "../src/index.main.sol";

interface IRange {
    function fill(uint256 base) external payable returns (bool);
    function get(uint256 k) external view returns (uint256);
}

interface Vm {
    struct Log { bytes32[] topics; bytes data; address emitter; }
    function recordLogs() external;
    function getRecordedLogs() external returns (Log[] memory);
}

contract DeployTest {
    Vm constant vm = Vm(address(uint160(uint256(keccak256("hevm cheat code")))));

    function test_rangeLoopWritesMapAndEmits() public {
        bytes memory code = abi.encodePacked(type(ReachContract).creationCode, abi.encode(uint256(0)));
        address c;
        assembly { c := create(0, add(code, 0x20), mload(code)) }
        require(c != address(0), "deploy failed");

        vm.recordLogs();
        IRange(c).fill(100);
        Vm.Log[] memory logs = vm.getRecordedLogs();

        for (uint256 i = 0; i < 6; i++) {
            uint256 want = (i % 2 == 0) ? 100 + i : 0;
            require(IRange(c).get(i) == want, "map entry wrong");
        }
        require(IRange(c).get(6) == 0, "wrote past the range");

        bytes32 sig = keccak256("wrote(uint256,uint256)");
        uint256 n = 0;
        for (uint256 j = 0; j < logs.length; j++) {
            if (logs[j].topics.length > 0 && logs[j].topics[0] == sig) {
                (uint256 k, uint256 v) = abi.decode(logs[j].data, (uint256, uint256));
                require(k == 2 * n && v == 100 + 2 * n, "event out of order or wrong");
                n++;
            }
        }
        require(n == 3, "expected exactly three wrote events");

        // A second call overwrites in place.
        IRange(c).fill(7);
        require(IRange(c).get(4) == 11 && IRange(c).get(1) == 0, "second fill wrong");
    }
}
