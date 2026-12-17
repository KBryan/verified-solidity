// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.26;

// Deploys the Reach-emitted contract (copied into src/ by run.sh) with
// xs = [1, 2, 3] and checks that the `ys` view holds [(1,1), (2,2), (3,3)].
// Before the fix, the loop reused one memory object, so every entry read
// (3, 3).
// The constructor's argument is the struct (uint256 time, uint256[3] xs),
// which is all static, so its ABI encoding is abi.encode(time, xs).
import {ReachContract} from "../src/index.main.sol";

interface IYs {
    struct Pair {
        uint256 a;
        uint256 b;
    }

    function ys() external view returns (Pair[3] memory);
}

contract DeployTest {
    function test_loopEntriesAreDistinct() public {
        uint256[3] memory xs = [uint256(1), 2, 3];
        bytes memory code = abi.encodePacked(type(ReachContract).creationCode, abi.encode(uint256(0), xs));
        address c;
        assembly {
            c := create(0, add(code, 0x20), mload(code))
        }
        require(c != address(0), "deploy failed");
        IYs.Pair[3] memory ys = IYs(c).ys();
        for (uint256 i = 0; i < 3; i++) {
            require(ys[i].a == xs[i] && ys[i].b == xs[i], "ys entry differs from its xs entry");
        }
    }
}
