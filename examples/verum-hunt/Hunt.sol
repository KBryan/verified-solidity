// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.26;

// The base of an adapter: makes the same calls on a deployed contract, on a
// local fork of its chain, and on the contract of a proved Verum model.
// scripts/verum-hunt.py runs it, and reads what it writes to seen/log. It
// decides nothing itself.
//
// An adapter is a contract called `Adapter` with:
//
//   attach()   names the accounts with `actor`, and deploys the model with
//              `deployModel`, to match what the target is at that block
//   look()     compares views with `same`; it runs at the start and after
//              each call, and may be left out
//   act(word)  makes one call on both with `both`, or says with `skip` why it
//              makes none. All of its choices come from `word`, so that a
//              sequence can be made again from its words
//
// `when` names the circumstance of the next call, so that hunt.json can accept
// a harmless difference in that circumstance only.
//
// Write it from what the target should do. Anything that it leaves out is not
// tested, so leave out nothing without `skip`.
//
// Each call on the target or the model is a transaction of its own, whose
// sender is also its origin. This needs `isolate` in foundry.toml, and calls
// that come from test_hunt() itself and not from a call to this contract.

interface Vm {
    function createSelectFork(string calldata url, uint256 blockNumber) external returns (uint256);
    function setEvmVersion(string calldata version) external;
    function envString(string calldata name) external view returns (string memory);
    function envUint(string calldata name) external view returns (uint256);
    function envAddress(string calldata name) external view returns (address);
    function getCode(string calldata artifact) external view returns (bytes memory);
    function deal(address who, uint256 balance) external;
    function prank(address sender, address origin) external;
    function roll(uint256 blockNumber) external;
    function warp(uint256 timestamp) external;
    function snapshotState() external returns (uint256);
    function revertToState(uint256 id) external returns (bool);
    function writeLine(string calldata path, string calldata data) external;
    function readLine(string calldata path) external view returns (string memory);
    function parseUint(string calldata text) external pure returns (uint256);
    function contains(string calldata text, string calldata part) external returns (bool);
    function deleteStateSnapshot(uint256 id) external returns (bool);
    function toString(address value) external pure returns (string memory);
    function toString(uint256 value) external pure returns (string memory);
    function toString(bytes calldata value) external pure returns (string memory);
    function toString(bytes32 value) external pure returns (string memory);
    function toString(bool value) external pure returns (string memory);
}

abstract contract Hunt {
    Vm constant vm = Vm(address(uint160(uint256(keccak256("hevm cheat code")))));
    string constant LOG = "seen/log";
    string constant WORDS = "seen/words";
    // More than a block allows on most chains. Without a limit, a call that
    // never ends would never be refused.
    uint256 constant GAS = 60_000_000;

    address target;
    address model;
    address[] actors;
    mapping(address => bool) known;
    bool private started;
    bool private attached;
    // This sequence has shown a difference, so the rest of it means nothing.
    bool private over;
    // What the last call showed, if it was a difference.
    string private kind;
    string private detail;
    string private circumstance;

    function attach() internal virtual;
    function act(uint256 word) internal virtual;
    function look() internal virtual {}

    // What the tool runs.

    function test_hunt() public {
        // Once: the target knows this address, and could call it.
        require(!started);
        started = true;
        vm.createSelectFork(vm.envString("HUNT_RPC"), vm.envUint("HUNT_BLOCK"));
        vm.setEvmVersion(vm.envString("HUNT_EVM"));
        target = vm.envAddress("HUNT_TARGET");
        // The tool looked at the code too, and must have been given the same.
        line(string.concat("code ", vm.toString(target.codehash)));
        try this.begin() {}
        catch (bytes memory why) {
            line(string.concat("cannot-attach ", vm.toString(why)));
            return;
        }
        for (uint256 i = 0; i < actors.length; i++) {
            line(string.concat("actor ", vm.toString(actors[i]), " ", vm.toString(known[actors[i]])));
        }
        if (vm.envUint("HUNT_REPLAY") == 1) return replay();
        uint256 sequences = vm.envUint("HUNT_SEQUENCES");
        uint256 calls = vm.envUint("HUNT_CALLS");
        uint256 seed = vm.envUint("HUNT_SEED");
        uint256 start = vm.snapshotState();
        for (uint256 s = 0; s < sequences; s++) {
            line("sequence");
            uint256 free;
            assembly ("memory-safe") {
                free := mload(0x40)
            }
            sequence(seed, s, calls);
            // Nothing in memory outlives a sequence, and there can be many.
            assembly ("memory-safe") {
                mstore(0x40, free)
            }
            require(vm.revertToState(start), "the state could not be restored");
        }
        line("end");
    }

    // The sequences in seen/words: for each, how many words, and the words.
    function replay() private {
        uint256 start = vm.snapshotState();
        for (string memory n = vm.readLine(WORDS); bytes(n).length > 0; n = vm.readLine(WORDS)) {
            uint256[] memory words = new uint256[](vm.parseUint(n));
            for (uint256 i = 0; i < words.length; i++) words[i] = vm.parseUint(vm.readLine(WORDS));
            line("sequence");
            for (uint256 i = 0; i < words.length && !over; i++) step(words[i]);
            require(vm.revertToState(start), "the state could not be restored");
        }
        line("end");
    }

    function begin() external {
        require(msg.sender == address(this));
        attach();
        require(model != address(0), "attach() deployed no model");
        require(target.balance == model.balance, "the target and the model hold different amounts");
        look();
        attached = true;
    }

    function sequence(uint256 seed, uint256 s, uint256 calls) private {
        for (uint256 i = 0; i < calls && !over; i++) {
            step(uint256(keccak256(abi.encode(seed, s, i))));
        }
        // Not when a sequence is made again: this is about the target, not about a difference.
        if (!over && actors.length > 0) probe(uint256(keccak256(abi.encode(seed, s, "probe"))));
    }

    // Does the target accept a call without data, or to a function that it does
    // not have? No search in the bytecode would find what that runs.
    function probe(uint256 word) private {
        address who = actors[pick(word, 0, actors.length)];
        bytes memory data = abi.encodePacked(bytes4(uint32(word >> 32)), new bytes(32 * pick(word, 1, 3)));
        for (uint256 value = 0; value < 2; value++) {
            (bool ok,,) = run(target, who, value, "");
            if (ok) line("accepts 0x");
            (ok,,) = run(target, who, value, data);
            if (ok) line(string.concat("accepts ", vm.toString(data)));
        }
    }

    function step(uint256 word) private {
        line(string.concat("word ", vm.toString(word)));
        circumstance = "";
        act(word);
    }

    // What an adapter uses.

    // An account that makes calls or is paid. What it receives is compared.
    // `privileged` is for owners and the like: a loss that needs one of them
    // is not the same as one that a stranger can cause.
    function actor(address who, bool privileged) internal {
        require(!attached, "actors are named in attach()");
        for (uint256 i = 0; i < actors.length; i++) require(actors[i] != who, "an actor is named twice");
        actors.push(who);
        known[who] = privileged;
    }

    function deployModel(address by, uint256 value, bytes memory args) internal {
        bytes memory code = abi.encodePacked(vm.getCode("Model.sol:ReachContract"), args);
        address a;
        vm.deal(by, value);
        vm.prank(by, by);
        assembly {
            a := create(value, add(code, 0x20), mload(code))
        }
        require(a != address(0), "the model refuses to be deployed like this");
        model = a;
    }

    // Names what is special about the next call. Say what the state is, and not
    // what you expect to happen.
    function when(string memory what) internal {
        circumstance = what;
    }

    // The same call on both. `answers`: compare what they return, byte by
    // byte. True if both accept it and nothing differs. After a difference
    // that hunt.json accepts, both are as they were before the call.
    function both(address who, uint256 value, bytes memory toTarget, bytes memory toModel, bool answers)
        internal
        returns (bool)
    {
        if (over) return false;
        require(attached && isActor(who), "calls are made in act(), by an actor");
        string memory name = vm.toString(toTarget.length < 4 ? bytes("") : abi.encodePacked(bytes4(toTarget)));
        string memory accepted = vm.envString("HUNT_ACCEPTED");
        bool undo = vm.contains(accepted, string.concat("|", name, " "));
        uint256 before = undo ? vm.snapshotState() : 0;
        bool ok = compare(who, value, toTarget, toModel, answers);
        if (bytes(kind).length == 0) {
            if (undo) vm.deleteStateSnapshot(before);
            return ok;
        }
        string memory what = string.concat(kind, " ", vm.toString(bytes(circumstance)));
        string memory any = string.concat("|", name, " ", kind, " *|");
        if (
            undo
                && (vm.contains(accepted, string.concat("|", name, " ", what, "|")) || vm.contains(accepted, any))
        ) {
            // This also undoes `kind`, and whatever else this contract stored.
            require(vm.revertToState(before), "the state could not be restored");
            line(string.concat("accepted ", what));
            return false;
        }
        over = true;
        line(string.concat("difference ", what, " ", vm.toString(bytes(detail))));
        return false;
    }

    function compare(address who, uint256 value, bytes memory toTarget, bytes memory toModel, bool answers)
        private
        returns (bool)
    {
        (bool okT, bytes memory retT, uint256[] memory paidT) = run(target, who, value, toTarget);
        (bool okM, bytes memory retM, uint256[] memory paidM) = run(model, who, value, toModel);
        line(
            string.concat(
                string.concat("call ", vm.toString(who), " ", vm.toString(value), " ", vm.toString(toTarget)),
                string.concat(" ", vm.toString(toModel), " ", vm.toString(okT), " ", vm.toString(okM)),
                string.concat(" ", vm.toString(answers))
            )
        );
        if (okT != okM) return differs(okT ? "only-target-accepts" : "only-model-accepts", "");
        if (okT) {
            for (uint256 i = 0; i < actors.length; i++) {
                if (paidT[i] != paidM[i]) return differs("paid-differently", amounts(actors[i], paidT[i], paidM[i]));
            }
            if (answers && keccak256(retT) != keccak256(retM)) {
                return differs("different-answer", string.concat(vm.toString(retT), " / ", vm.toString(retM)));
            }
        }
        if (target.balance != model.balance) {
            return differs("holds-differently", amounts(target, target.balance, model.balance));
        }
        look();
        return okT;
    }

    // The same question to both, which must have the same answer.
    function same(bytes memory toTarget, bytes memory toModel) internal {
        if (over || bytes(kind).length > 0) return;
        (bool okT, bytes memory retT) = target.staticcall{gas: GAS}(toTarget);
        (bool okM, bytes memory retM) = model.staticcall{gas: GAS}(toModel);
        bool agree = okT == okM && (!okT || keccak256(retT) == keccak256(retM));
        if (!attached) {
            require(agree, "a view of the target and the model differs at the start");
            require(okT, "a view fails at the start");
        }
        line(string.concat("view ", vm.toString(toTarget)));
        if (!agree) differs("different-view", string.concat(vm.toString(retT), " / ", vm.toString(retM)));
    }

    // Says that a call is not made, and why. The report counts these.
    function skip(string memory reason) internal {
        line(string.concat("skip ", vm.toString(bytes(reason))));
    }

    function wait(uint256 blocks, uint256 secs) internal {
        vm.roll(block.number + blocks);
        vm.warp(block.timestamp + secs);
        line(string.concat("wait ", vm.toString(blocks), " ", vm.toString(secs)));
    }

    // Slices of the word, so that choices are independent. `at` is below 32.
    function pick(uint256 word, uint256 at, uint256 n) internal pure returns (uint256) {
        return (word >> (8 * at)) % 256 % n;
    }

    // Amounts near the limits that matter; a uniform one is nearly always huge.
    function amount(uint256 word, uint256 at, uint256 limit) internal pure returns (uint256) {
        uint256 k = pick(word, at, 10);
        unchecked {
            if (k == 0) return 0;
            if (k == 1) return 1;
            if (k == 2) return limit;
            if (k == 3) return limit + 1;
            if (k == 4) return limit - 1;
            if (k == 5) return type(uint256).max;
            if (k == 6) return limit / 2;
        }
        return pick(word, at + 1, 100);
    }

    // The rest is for this contract.

    function isActor(address who) private view returns (bool) {
        for (uint256 i = 0; i < actors.length; i++) if (actors[i] == who) return true;
        return false;
    }

    function run(address to, address who, uint256 value, bytes memory data)
        private
        returns (bool ok, bytes memory ret, uint256[] memory paid)
    {
        for (uint256 i = 0; i < actors.length; i++) vm.deal(actors[i], 0);
        vm.deal(who, value);
        vm.prank(who, who);
        (ok, ret) = to.call{value: value, gas: GAS}(data);
        paid = new uint256[](actors.length);
        for (uint256 i = 0; i < actors.length; i++) paid[i] = actors[i].balance;
    }

    function differs(string memory how, string memory more) private returns (bool) {
        (kind, detail) = (how, more);
        return false;
    }

    function amounts(address who, uint256 t, uint256 m) private pure returns (string memory) {
        return string.concat(vm.toString(who), ": ", vm.toString(t), " / ", vm.toString(m));
    }

    function line(string memory text) private {
        vm.writeLine(LOG, text);
    }
}
