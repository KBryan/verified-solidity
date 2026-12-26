// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.26;

import "./Scenarios.sol";

// Size and gas of the generated contracts and of the references, over the
// same calls. It reports and never fails on a number: run
//   forge test --isolate --match-test test_benchmark -vvvv
// With --isolate each call is a transaction of its own, so gas includes the
// transaction's base cost and calldata, and storage starts cold.

abstract contract Benchmark is Scenario {
    event Size(string contractName, uint256 generated, uint256 handWritten);
    event Create(uint256 generated, uint256 handWritten);
    event Step(uint256 number, uint256 generated, uint256 handWritten);

    uint256 steps;

    function timedCreate(uint256 value, bytes memory code) internal returns (address a, uint256 used) {
        vm.deal(host, value);
        vm.prank(host);
        assembly {
            used := gas()
            a := create(value, add(code, 0x20), mload(code))
            used := sub(used, gas())
        }
        require(a != address(0), "deploy");
    }

    function begin(string memory name, uint256 value, bytes memory genArgs, bytes memory refCode) internal override {
        uint256 g;
        uint256 r;
        (app, g) = timedCreate(value, abi.encodePacked(vm.getCode(string.concat(name, ".sol:ReachContract")), genArgs));
        (ref, r) = timedCreate(value, refCode);
        emit Size(name, app.code.length, ref.code.length);
        emit Create(g, r);
    }

    function timedCall(address target, address who, uint256 value, bytes memory data) internal returns (uint256 used) {
        vm.deal(who, value);
        vm.prank(who);
        bool ok;
        assembly {
            used := gas()
            ok := call(gas(), target, value, add(data, 0x20), mload(data), 0, 0)
            used := sub(used, gas())
        }
        require(ok, "a legitimate step was refused");
    }

    function step(address who, uint256 value, bytes memory g, bytes memory r, uint256) internal override {
        emit Step(++steps, timedCall(app, who, value, g), timedCall(ref, who, value, r));
    }

    function test_benchmark() public {
        play();
        require(steps > 0, "nothing ran");
    }
}

contract HelloBenchmark is Benchmark, HelloScenario {}

contract CalculatorBenchmark is Benchmark, CalculatorScenario {}

contract HealthBenchmark is Benchmark, HealthScenario {}

contract InventoryBenchmark is Benchmark, InventoryScenario {}

contract CoinTossBenchmark is Benchmark, CoinTossScenario {}

contract RpsBenchmark is Benchmark, RpsScenario {}

contract ShopBenchmark is Benchmark, ShopScenario {}

contract EscrowBenchmark is Benchmark, EscrowScenario {}

contract AuctionBenchmark is Benchmark, AuctionScenario {}

contract MultisigBenchmark is Benchmark, MultisigScenario {}

contract GranaryBenchmark is Benchmark, GranaryScenario {}

contract CoordinationBenchmark is Benchmark, CoordinationScenario {}

contract VaultBenchmark is Benchmark, VaultScenario {}

contract PullAuctionBenchmark is Benchmark, PullAuctionScenario {}

contract TreasuryBenchmark is Benchmark, TreasuryScenario {}
